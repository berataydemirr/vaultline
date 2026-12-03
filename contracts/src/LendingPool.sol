// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {ERC4626} from "@openzeppelin/contracts/token/ERC20/extensions/ERC4626.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

/// @title LendingPool
/// @notice Stablecoin credit line secured by tokenized fund shares and other collateral.
///
/// Lenders deposit the stablecoin and hold ERC-4626 shares whose value grows with borrower interest.
/// Borrowers post listed collateral and draw the stablecoin up to each collateral's loan-to-value.
/// Interest follows a kinked utilization curve and a reserve factor accrues to the protocol.
/// When a position's health factor falls below 1, anyone holding the stablecoin can repay part of
/// the debt and receive collateral at a discount. Permissioned collateral (RWAToken) keeps its own
/// rules: the pool and the liquidator must be on the issuer's allowlist to receive it.
///
/// @dev Units: USD values are WAD (1e18), the borrow index is RAY (1e27), oracle prices keep their
///      own decimals. The borrowed stablecoin is valued at exactly $1.
contract LendingPool is ERC4626, AccessControl, ReentrancyGuard, Pausable {
    using SafeERC20 for IERC20;
    using Math for uint256;

    uint256 private constant WAD = 1e18;
    uint256 private constant RAY = 1e27;
    uint256 private constant BPS = 10_000;
    uint256 private constant YEAR = 365 days;

    bytes32 public constant RISK_ROLE = keccak256("RISK_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");

    // ================================================================ types

    struct Collateral {
        bool listed;
        bool enabled; // disabled: protects existing positions, grants no new borrow power
        AggregatorV3Interface oracle;
        uint8 tokenDecimals;
        uint8 oracleDecimals;
        uint16 ltvBps;
        uint16 liqThresholdBps;
        uint16 liqBonusBps;
        uint32 maxPriceAge;
        uint256 supplyCap; // token units, 0 = no cap
        uint256 totalPosted;
    }

    struct RateModel {
        uint64 baseRate; // WAD per year
        uint64 slope1; // WAD per year, added linearly up to the kink
        uint64 slope2; // WAD per year, added linearly from the kink to 100%
        uint64 kink; // WAD utilization
    }

    struct Account {
        uint256 collateralValue; // WAD USD
        uint256 borrowLimit; // WAD USD, sum of value x LTV
        uint256 liquidationLimit; // WAD USD, sum of value x liquidation threshold
        uint256 debt; // stablecoin units
        uint256 healthFactor; // WAD, max uint when there is no debt
    }

    struct Market {
        uint256 totalAssets;
        uint256 totalDebt;
        uint256 cash;
        uint256 reserves;
        uint256 utilization; // WAD
        uint256 borrowRate; // WAD per year
        uint256 supplyRate; // WAD per year
        uint256 borrowIndex; // RAY
        uint256 borrowerCount;
    }

    // ================================================================ storage

    uint256 private immutable _unit; // 10 ** stablecoin decimals

    mapping(address token => Collateral) public collaterals;
    address[] public collateralTokens;

    mapping(address user => mapping(address token => uint256)) public collateralOf;
    mapping(address user => uint256) public scaledDebtOf;
    uint256 public totalScaledDebt;

    uint256 public borrowIndex = RAY;
    uint256 public lastAccrual;
    uint256 public reserves;

    RateModel public rateModel;
    uint16 public reserveFactorBps = 1_000;
    uint16 public closeFactorBps = 5_000;

    address[] private _borrowers;
    mapping(address => bool) private _known;

    // ================================================================ events

    event CollateralListed(address indexed token, address oracle, uint16 ltvBps, uint16 liqThresholdBps, uint16 liqBonusBps);
    event CollateralConfigured(address indexed token);
    event CollateralPosted(address indexed user, address indexed token, uint256 amount);
    event CollateralWithdrawn(address indexed user, address indexed token, uint256 amount);
    event Borrowed(address indexed user, uint256 amount);
    event Repaid(address indexed payer, address indexed user, uint256 amount);
    event Liquidated(
        address indexed liquidator, address indexed borrower, address indexed token, uint256 repaid, uint256 seized
    );
    event Accrued(uint256 borrowIndex, uint256 interest, uint256 reservesAdded);
    event RateModelSet(RateModel model);
    event ReservesWithdrawn(address indexed to, uint256 amount);

    // ================================================================ errors

    error ZeroAmount();
    error BadConfig();
    error NotListed(address token);
    error NotEnabled(address token);
    error CapExceeded(address token);
    error ExceedsBalance();
    error Undercollateralized();
    error NotEnoughLiquidity();
    error Healthy();
    error StalePrice(address token);
    error BadPrice(address token);

    // ================================================================ setup

    constructor(IERC20Metadata stablecoin, string memory name_, string memory symbol_, address admin)
        ERC4626(stablecoin)
        ERC20(name_, symbol_)
    {
        _unit = 10 ** stablecoin.decimals();
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(RISK_ROLE, admin);
        _grantRole(PAUSER_ROLE, admin);
        lastAccrual = block.timestamp;
        rateModel = RateModel({baseRate: 0.02e18, slope1: 0.08e18, slope2: 1e18, kink: 0.8e18});
    }

    // ================================================================ admin

    function listCollateral(
        address token,
        AggregatorV3Interface oracle,
        uint16 ltvBps,
        uint16 liqThresholdBps,
        uint16 liqBonusBps,
        uint32 maxPriceAge,
        uint256 supplyCap
    ) external onlyRole(RISK_ROLE) {
        if (token == address(0) || token == asset() || collaterals[token].listed) revert BadConfig();
        _checkRisk(ltvBps, liqThresholdBps, liqBonusBps);
        collaterals[token] = Collateral({
            listed: true,
            enabled: true,
            oracle: oracle,
            tokenDecimals: IERC20Metadata(token).decimals(),
            oracleDecimals: oracle.decimals(),
            ltvBps: ltvBps,
            liqThresholdBps: liqThresholdBps,
            liqBonusBps: liqBonusBps,
            maxPriceAge: maxPriceAge,
            supplyCap: supplyCap,
            totalPosted: 0
        });
        collateralTokens.push(token);
        emit CollateralListed(token, address(oracle), ltvBps, liqThresholdBps, liqBonusBps);
    }

    function configureCollateral(
        address token,
        bool enabled,
        uint16 ltvBps,
        uint16 liqThresholdBps,
        uint16 liqBonusBps,
        uint32 maxPriceAge,
        uint256 supplyCap
    ) external onlyRole(RISK_ROLE) {
        Collateral storage c = collaterals[token];
        if (!c.listed) revert NotListed(token);
        _checkRisk(ltvBps, liqThresholdBps, liqBonusBps);
        c.enabled = enabled;
        c.ltvBps = ltvBps;
        c.liqThresholdBps = liqThresholdBps;
        c.liqBonusBps = liqBonusBps;
        c.maxPriceAge = maxPriceAge;
        c.supplyCap = supplyCap;
        emit CollateralConfigured(token);
    }

    function setOracle(address token, AggregatorV3Interface oracle) external onlyRole(RISK_ROLE) {
        Collateral storage c = collaterals[token];
        if (!c.listed) revert NotListed(token);
        c.oracle = oracle;
        c.oracleDecimals = oracle.decimals();
        emit CollateralConfigured(token);
    }

    function setRateModel(RateModel calldata m) external onlyRole(RISK_ROLE) {
        if (m.kink == 0 || m.kink >= WAD) revert BadConfig();
        accrue();
        rateModel = m;
        emit RateModelSet(m);
    }

    function setReserveFactor(uint16 bps) external onlyRole(RISK_ROLE) {
        if (bps > 5_000) revert BadConfig();
        accrue();
        reserveFactorBps = bps;
    }

    function setCloseFactor(uint16 bps) external onlyRole(RISK_ROLE) {
        if (bps == 0 || bps > BPS) revert BadConfig();
        closeFactorBps = bps;
    }

    function withdrawReserves(address to, uint256 amount) external onlyRole(DEFAULT_ADMIN_ROLE) nonReentrant {
        accrue();
        if (amount > reserves || amount > _cash()) revert NotEnoughLiquidity();
        reserves -= amount;
        IERC20(asset()).safeTransfer(to, amount);
        emit ReservesWithdrawn(to, amount);
    }

    function pause() external onlyRole(PAUSER_ROLE) {
        _pause();
    }

    function unpause() external onlyRole(PAUSER_ROLE) {
        _unpause();
    }

    /// @dev LTV <= threshold < 100%, and threshold x (1 + bonus) < 100% so a liquidation at the
    ///      threshold never needs more collateral than the position holds.
    function _checkRisk(uint16 ltv, uint16 threshold, uint16 bonus) private pure {
        if (ltv == 0 || ltv > threshold || threshold >= BPS || bonus > 2_000) revert BadConfig();
        if (uint256(threshold) * (BPS + bonus) >= BPS * BPS) revert BadConfig();
    }

    // ================================================================ interest

    function accrue() public {
        if (block.timestamp == lastAccrual) return;
        (uint256 index, uint256 interest, uint256 toReserves) = _pendingAccrual();
        lastAccrual = block.timestamp;
        if (interest == 0) return;
        borrowIndex = index;
        reserves += toReserves;
        emit Accrued(index, interest, toReserves);
    }

    /// @dev Interest up to now without writing state; every view uses this so reads are current.
    function _pendingAccrual() private view returns (uint256 index, uint256 interest, uint256 toReserves) {
        index = borrowIndex;
        uint256 elapsed = block.timestamp - lastAccrual;
        if (elapsed == 0 || totalScaledDebt == 0) return (index, 0, 0);
        uint256 debt = totalScaledDebt.mulDiv(index, RAY);
        uint256 rate = _rate(_cash(), debt, reserves);
        index += index.mulDiv(rate * elapsed, WAD * YEAR);
        interest = totalScaledDebt.mulDiv(index, RAY) - debt;
        toReserves = interest * reserveFactorBps / BPS;
    }

    function _utilization(uint256 cash, uint256 debt, uint256 reserves_) private pure returns (uint256) {
        if (debt == 0) return 0;
        uint256 supplied = cash + debt - reserves_;
        return supplied == 0 ? 0 : Math.min(debt.mulDiv(WAD, supplied), WAD);
    }

    function _rate(uint256 cash, uint256 debt, uint256 reserves_) private view returns (uint256) {
        uint256 u = _utilization(cash, debt, reserves_);
        RateModel memory m = rateModel;
        if (u <= m.kink) return m.baseRate + uint256(m.slope1).mulDiv(u, m.kink);
        return m.baseRate + m.slope1 + uint256(m.slope2).mulDiv(u - m.kink, WAD - m.kink);
    }

    function _cash() private view returns (uint256) {
        return IERC20(asset()).balanceOf(address(this));
    }

    /// @dev Cash lenders and borrowers can draw: everything except what is owed to the protocol.
    function _liquidity() private view returns (uint256) {
        (,, uint256 toReserves) = _pendingAccrual();
        uint256 owed = reserves + toReserves;
        uint256 cash = _cash();
        return cash > owed ? cash - owed : 0;
    }

    // ================================================================ lenders (ERC-4626)

    /// @dev 12 extra share decimals: 18-decimal shares and a virtual offset against donation attacks.
    function _decimalsOffset() internal pure override returns (uint8) {
        return 12;
    }

    function totalAssets() public view override returns (uint256) {
        (uint256 index,, uint256 toReserves) = _pendingAccrual();
        return _cash() + totalScaledDebt.mulDiv(index, RAY) - reserves - toReserves;
    }

    function maxDeposit(address) public view override returns (uint256) {
        return paused() ? 0 : type(uint256).max;
    }

    function maxMint(address) public view override returns (uint256) {
        return paused() ? 0 : type(uint256).max;
    }

    function maxWithdraw(address owner) public view override returns (uint256) {
        return Math.min(super.maxWithdraw(owner), _liquidity());
    }

    function maxRedeem(address owner) public view override returns (uint256) {
        uint256 shares = balanceOf(owner);
        uint256 liquidity = _liquidity();
        return previewRedeem(shares) <= liquidity ? shares : convertToShares(liquidity);
    }

    function deposit(uint256 assets, address receiver) public override nonReentrant returns (uint256) {
        accrue();
        return super.deposit(assets, receiver);
    }

    function mint(uint256 shares, address receiver) public override nonReentrant returns (uint256) {
        accrue();
        return super.mint(shares, receiver);
    }

    function withdraw(uint256 assets, address receiver, address owner) public override nonReentrant returns (uint256) {
        accrue();
        return super.withdraw(assets, receiver, owner);
    }

    function redeem(uint256 shares, address receiver, address owner) public override nonReentrant returns (uint256) {
        accrue();
        return super.redeem(shares, receiver, owner);
    }

    // ================================================================ borrowers

    function depositCollateral(address token, uint256 amount) external nonReentrant whenNotPaused {
        if (amount == 0) revert ZeroAmount();
        Collateral storage c = collaterals[token];
        if (!c.enabled) revert NotEnabled(token);

        uint256 before = IERC20(token).balanceOf(address(this));
        IERC20(token).safeTransferFrom(msg.sender, address(this), amount);
        uint256 received = IERC20(token).balanceOf(address(this)) - before;

        if (c.supplyCap != 0 && c.totalPosted + received > c.supplyCap) revert CapExceeded(token);
        collateralOf[msg.sender][token] += received;
        c.totalPosted += received;
        emit CollateralPosted(msg.sender, token, received);
    }

    /// @notice Withdraw collateral; pass type(uint256).max for all of it. Must stay within the borrow limit.
    function withdrawCollateral(address token, uint256 amount) external nonReentrant {
        if (amount == 0) revert ZeroAmount();
        accrue();
        uint256 posted = collateralOf[msg.sender][token];
        if (amount == type(uint256).max) amount = posted;
        if (amount > posted) revert ExceedsBalance();

        collateralOf[msg.sender][token] = posted - amount;
        collaterals[token].totalPosted -= amount;
        Account memory a = _account(msg.sender);
        if (_toWad(a.debt) > a.borrowLimit) revert Undercollateralized();

        IERC20(token).safeTransfer(msg.sender, amount);
        emit CollateralWithdrawn(msg.sender, token, amount);
    }

    function borrow(uint256 amount) external nonReentrant whenNotPaused {
        if (amount == 0) revert ZeroAmount();
        accrue();
        if (amount > _liquidity()) revert NotEnoughLiquidity();

        uint256 scaled = amount.mulDiv(RAY, borrowIndex, Math.Rounding.Ceil);
        scaledDebtOf[msg.sender] += scaled;
        totalScaledDebt += scaled;
        Account memory a = _account(msg.sender);
        if (_toWad(a.debt) > a.borrowLimit) revert Undercollateralized();

        if (!_known[msg.sender]) {
            _known[msg.sender] = true;
            _borrowers.push(msg.sender);
        }
        IERC20(asset()).safeTransfer(msg.sender, amount);
        emit Borrowed(msg.sender, amount);
    }

    /// @notice Repay `onBehalfOf`'s debt; pass type(uint256).max to repay it all. Returns the amount paid.
    function repay(uint256 amount, address onBehalfOf) external nonReentrant returns (uint256 paid) {
        if (amount == 0) revert ZeroAmount();
        accrue();
        paid = _repay(msg.sender, onBehalfOf, amount);
        emit Repaid(msg.sender, onBehalfOf, paid);
    }

    function _repay(address payer, address user, uint256 amount) private returns (uint256) {
        uint256 scaled = scaledDebtOf[user];
        uint256 debt = scaled.mulDiv(borrowIndex, RAY, Math.Rounding.Ceil);
        uint256 burned;
        if (amount >= debt) {
            amount = debt;
            burned = scaled;
        } else {
            burned = amount.mulDiv(RAY, borrowIndex); // rounds down: the pool keeps the dust
        }
        if (amount == 0) return 0;
        scaledDebtOf[user] = scaled - burned;
        totalScaledDebt -= burned;
        IERC20(asset()).safeTransferFrom(payer, address(this), amount);
        return amount;
    }

    // ================================================================ liquidation

    /// @notice Repay up to `maxRepay` of an unhealthy position's debt and take `token` collateral at a discount.
    /// @dev Repayment is capped by the close factor (whole debt below 10 stablecoin units, to avoid dust)
    ///      and by the collateral available; in the second case all of it is seized and the repayment shrinks.
    function liquidate(address borrower, address token, uint256 maxRepay)
        external
        nonReentrant
        whenNotPaused
        returns (uint256 repaid, uint256 seized)
    {
        if (maxRepay == 0) revert ZeroAmount();
        accrue();
        Account memory a = _account(borrower);
        if (a.healthFactor >= WAD) revert Healthy();

        Collateral storage c = collaterals[token];
        uint256 posted = collateralOf[borrower][token];
        if (!c.listed) revert NotListed(token);
        if (posted == 0) revert ExceedsBalance();

        uint256 cap = a.debt <= 10 * _unit ? a.debt : a.debt * closeFactorBps / BPS;
        repaid = Math.min(maxRepay, cap);

        uint256 price = _price(token, c);
        uint256 seizeValue = _toWad(repaid).mulDiv(BPS + c.liqBonusBps, BPS);
        seized = _toTokens(seizeValue, price, c);
        if (seized > posted) {
            seized = posted;
            repaid = _fromWad(_value(posted, price, c).mulDiv(BPS, BPS + c.liqBonusBps));
        }

        repaid = _repay(msg.sender, borrower, repaid);
        collateralOf[borrower][token] = posted - seized;
        c.totalPosted -= seized;
        IERC20(token).safeTransfer(msg.sender, seized);
        emit Liquidated(msg.sender, borrower, token, repaid, seized);
    }

    // ================================================================ pricing

    function _price(address token, Collateral storage c) private view returns (uint256) {
        (, int256 answer,, uint256 updatedAt,) = c.oracle.latestRoundData();
        if (answer <= 0) revert BadPrice(token);
        if (block.timestamp - updatedAt > c.maxPriceAge) revert StalePrice(token);
        return uint256(answer);
    }

    function _value(uint256 amount, uint256 price, Collateral storage c) private view returns (uint256) {
        return amount.mulDiv(price * WAD, 10 ** (uint256(c.tokenDecimals) + c.oracleDecimals));
    }

    function _toTokens(uint256 valueWad, uint256 price, Collateral storage c) private view returns (uint256) {
        return valueWad.mulDiv(10 ** (uint256(c.tokenDecimals) + c.oracleDecimals), price * WAD);
    }

    function _toWad(uint256 assets) private view returns (uint256) {
        return assets * WAD / _unit;
    }

    function _fromWad(uint256 wad) private view returns (uint256) {
        return wad * _unit / WAD;
    }

    // ================================================================ views

    function _account(address user) private view returns (Account memory a) {
        for (uint256 i; i < collateralTokens.length; ++i) {
            address token = collateralTokens[i];
            uint256 amount = collateralOf[user][token];
            if (amount == 0) continue;
            Collateral storage c = collaterals[token];
            uint256 v = _value(amount, _price(token, c), c);
            a.collateralValue += v;
            if (c.enabled) a.borrowLimit += v * c.ltvBps / BPS;
            a.liquidationLimit += v * c.liqThresholdBps / BPS;
        }
        (uint256 index,,) = _pendingAccrual();
        a.debt = scaledDebtOf[user].mulDiv(index, RAY, Math.Rounding.Ceil);
        a.healthFactor = a.debt == 0 ? type(uint256).max : a.liquidationLimit.mulDiv(WAD, _toWad(a.debt));
    }

    function getAccount(address user) external view returns (Account memory) {
        return _account(user);
    }

    function healthFactor(address user) external view returns (uint256) {
        return _account(user).healthFactor;
    }

    function debtOf(address user) external view returns (uint256) {
        (uint256 index,,) = _pendingAccrual();
        return scaledDebtOf[user].mulDiv(index, RAY, Math.Rounding.Ceil);
    }

    /// @notice How much more `user` can borrow right now, limited by collateral and pool liquidity.
    function availableToBorrow(address user) external view returns (uint256) {
        Account memory a = _account(user);
        uint256 debtWad = _toWad(a.debt);
        if (a.borrowLimit <= debtWad) return 0;
        return Math.min(_fromWad(a.borrowLimit - debtWad), _liquidity());
    }

    function getMarket() external view returns (Market memory m) {
        (uint256 index,, uint256 toReserves) = _pendingAccrual();
        m.cash = _cash();
        m.totalDebt = totalScaledDebt.mulDiv(index, RAY);
        m.reserves = reserves + toReserves;
        m.totalAssets = m.cash + m.totalDebt - m.reserves;
        m.utilization = _utilization(m.cash, m.totalDebt, m.reserves);
        m.borrowRate = _rate(m.cash, m.totalDebt, m.reserves);
        m.supplyRate = m.borrowRate.mulDiv(m.utilization, WAD) * (BPS - reserveFactorBps) / BPS;
        m.borrowIndex = index;
        m.borrowerCount = _borrowers.length;
    }

    function getPrice(address token) external view returns (uint256 price, uint8 decimals_) {
        Collateral storage c = collaterals[token];
        if (!c.listed) revert NotListed(token);
        return (_price(token, c), c.oracleDecimals);
    }

    function getCollateralTokens() external view returns (address[] memory) {
        return collateralTokens;
    }

    function getBorrowers() external view returns (address[] memory) {
        return _borrowers;
    }
}
