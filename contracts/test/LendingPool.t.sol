// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {ERC4626} from "@openzeppelin/contracts/token/ERC20/extensions/ERC4626.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

import {LendingPool} from "../src/LendingPool.sol";
import {RWAToken} from "../src/RWAToken.sol";
import {NavOracle} from "../src/NavOracle.sol";
import {TestTRY} from "../src/TestTRY.sol";

contract LendingPoolTest is Test {
    LendingPool pool;
    RWAToken fund;
    NavOracle nav;
    TestTRY usdc;

    address admin = makeAddr("admin");
    address lender = makeAddr("lender");
    address borrower = makeAddr("borrower");
    address keeper = makeAddr("keeper"); // allowlisted liquidator
    address stranger = makeAddr("stranger"); // not allowlisted

    int256 constant ONE_DOLLAR = 1e8;

    function setUp() public {
        vm.warp(1_800_000_000);
        usdc = new TestTRY(admin);
        fund = new RWAToken("Tokenized Treasury MMF", "tMMF", admin, 100_000e18);
        nav = new NavOracle("tMMF / USD NAV", ONE_DOLLAR, admin);
        pool = new LendingPool(IERC20Metadata(address(usdc)), "Vaultline tUSDC", "vlUSDC", admin);

        vm.startPrank(admin);
        pool.listCollateral(address(fund), AggregatorV3Interface(address(nav)), 8_500, 9_000, 300, 2 days, 0);
        fund.setAllowed(address(pool), true);
        fund.setAllowed(borrower, true);
        fund.setAllowed(keeper, true);
        fund.mint(borrower, 100_000e18);
        usdc.mint(lender, 1_000_000e6);
        usdc.mint(keeper, 1_000_000e6);
        usdc.mint(borrower, 50_000e6);
        usdc.mint(stranger, 100_000e6);
        vm.stopPrank();

        for (uint256 i; i < 4; ++i) {
            address who = [lender, borrower, keeper, stranger][i];
            vm.startPrank(who);
            usdc.approve(address(pool), type(uint256).max);
            fund.approve(address(pool), type(uint256).max);
            vm.stopPrank();
        }

        vm.prank(lender);
        pool.deposit(500_000e6, lender);
    }

    function _open(uint256 collateral, uint256 debt) internal {
        vm.startPrank(borrower);
        pool.depositCollateral(address(fund), collateral);
        pool.borrow(debt);
        vm.stopPrank();
    }

    function _shock(int256 price) internal {
        vm.prank(admin);
        nav.publish(price);
    }

    // ================================================================ lenders

    function test_Deposit_MintsShares() public view {
        assertEq(pool.totalAssets(), 500_000e6);
        assertEq(pool.decimals(), 18);
        assertEq(pool.convertToAssets(pool.balanceOf(lender)), 500_000e6);
    }

    function test_Deposit_RevertsWhenPaused() public {
        vm.prank(admin);
        pool.pause();
        vm.prank(lender);
        vm.expectRevert();
        pool.deposit(1e6, lender);
    }

    function test_Withdraw_ReturnsAssets() public {
        vm.prank(lender);
        pool.withdraw(200_000e6, lender, lender);
        assertEq(usdc.balanceOf(lender), 700_000e6);
        assertEq(pool.totalAssets(), 300_000e6);
    }

    function test_Withdraw_RevertsBeyondIdleCash() public {
        _open(100_000e18, 80_000e6);
        assertEq(pool.maxWithdraw(lender), 420_000e6);
        vm.prank(lender);
        vm.expectRevert(abi.encodeWithSelector(ERC4626.ERC4626ExceededMaxWithdraw.selector, lender, 450_000e6, 420_000e6));
        pool.withdraw(450_000e6, lender, lender);
    }

    function test_Withdraw_RevertsForOtherOwnerWithoutAllowance() public {
        vm.prank(stranger);
        vm.expectRevert();
        pool.withdraw(1e6, stranger, lender);
    }

    function test_Redeem_FullExitAfterInterest() public {
        _open(100_000e18, 80_000e6);
        vm.warp(block.timestamp + 365 days);
        _shock(ONE_DOLLAR);
        vm.prank(borrower);
        pool.repay(type(uint256).max, borrower);

        uint256 shares = pool.balanceOf(lender);
        assertEq(pool.maxRedeem(lender), shares);
        vm.prank(lender);
        pool.redeem(shares, lender, lender);
        assertGt(usdc.balanceOf(lender), 1_000_000e6); // principal + interest
        assertEq(pool.balanceOf(lender), 0);
    }

    function test_FirstDepositorDonationAttack_IsUnprofitable() public {
        LendingPool fresh = new LendingPool(IERC20Metadata(address(usdc)), "x", "x", admin);
        vm.startPrank(stranger);
        usdc.approve(address(fresh), type(uint256).max);
        fresh.deposit(1, stranger); // 1 wei
        usdc.transfer(address(fresh), 50_000e6); // donation to inflate share price
        vm.stopPrank();

        vm.startPrank(lender);
        usdc.approve(address(fresh), type(uint256).max);
        fresh.deposit(10_000e6, lender);
        vm.stopPrank();
        // Victim keeps (almost) everything thanks to the 12-decimal virtual offset.
        assertApproxEqRel(fresh.previewRedeem(fresh.balanceOf(lender)), 10_000e6, 0.0001e18);
    }

    // ================================================================ interest

    function test_Interest_AccruesToLendersAndReserves() public {
        _open(100_000e18, 80_000e6);
        uint256 before = pool.totalAssets();
        vm.warp(block.timestamp + 365 days);

        // utilization 16% -> 2% + 8% * 0.16 / 0.8 = 3.6% per year (simple over one accrual)
        uint256 debt = pool.debtOf(borrower);
        assertApproxEqRel(debt, 82_880e6, 0.001e18);

        pool.accrue();
        uint256 interest = debt - 80_000e6;
        assertApproxEqAbs(pool.reserves(), interest / 10, 2);
        assertApproxEqAbs(pool.totalAssets() - before, interest - interest / 10, 2);
    }

    function test_RateModel_SteepAboveKink() public {
        vm.startPrank(admin);
        fund.mint(borrower, 900_000e18);
        vm.stopPrank();
        _open(1_000_000e18, 450_000e6); // 90% utilization
        LendingPool.Market memory m = pool.getMarket();
        assertEq(m.utilization, 0.9e18);
        // 2% + 8% + 100% * (0.9 - 0.8) / 0.2 = 60%
        assertEq(m.borrowRate, 0.6e18);
    }

    // ================================================================ collateral

    function test_DepositCollateral_Posts() public {
        vm.prank(borrower);
        pool.depositCollateral(address(fund), 10_000e18);
        assertEq(pool.collateralOf(borrower, address(fund)), 10_000e18);
        assertEq(fund.balanceOf(address(pool)), 10_000e18);
    }

    function test_DepositCollateral_RevertsForUnlistedToken() public {
        vm.prank(borrower);
        vm.expectRevert(abi.encodeWithSelector(LendingPool.NotEnabled.selector, address(usdc)));
        pool.depositCollateral(address(usdc), 1e6);
    }

    function test_DepositCollateral_RevertsAboveCap() public {
        vm.prank(admin);
        pool.configureCollateral(address(fund), true, 8_500, 9_000, 300, 2 days, 5_000e18);
        vm.prank(borrower);
        vm.expectRevert(abi.encodeWithSelector(LendingPool.CapExceeded.selector, address(fund)));
        pool.depositCollateral(address(fund), 5_001e18);
    }

    function test_DepositCollateral_RevertsWhenKycRevoked() public {
        vm.prank(admin);
        fund.setAllowed(borrower, false);
        vm.prank(borrower);
        vm.expectRevert(abi.encodeWithSelector(RWAToken.NotAllowed.selector, borrower));
        pool.depositCollateral(address(fund), 1_000e18);
    }

    function test_WithdrawCollateral_WithinLimit() public {
        _open(100_000e18, 50_000e6);
        vm.prank(borrower);
        pool.withdrawCollateral(address(fund), 40_000e18); // 60k * 85% = 51k >= 50k
        assertEq(pool.collateralOf(borrower, address(fund)), 60_000e18);
        assertEq(fund.balanceOf(borrower), 40_000e18);
    }

    function test_WithdrawCollateral_RevertsWhenUndercollateralized() public {
        _open(100_000e18, 50_000e6);
        vm.prank(borrower);
        vm.expectRevert(LendingPool.Undercollateralized.selector);
        pool.withdrawCollateral(address(fund), 45_000e18);
    }

    function test_WithdrawCollateral_RevertsAboveBalance() public {
        vm.prank(borrower);
        pool.depositCollateral(address(fund), 1_000e18);
        vm.prank(borrower);
        vm.expectRevert(LendingPool.ExceedsBalance.selector);
        pool.withdrawCollateral(address(fund), 1_001e18);
    }

    // ================================================================ borrowing

    function test_Borrow_UpToLtv() public {
        vm.prank(borrower);
        pool.depositCollateral(address(fund), 100_000e18);
        assertEq(pool.availableToBorrow(borrower), 85_000e6);
        vm.prank(borrower);
        pool.borrow(85_000e6);
        assertEq(usdc.balanceOf(borrower), 135_000e6);
        // HF = 90k / 85k
        assertApproxEqRel(pool.healthFactor(borrower), uint256(90_000) * 1e18 / 85_000, 1e9);
    }

    function test_Borrow_RevertsAboveLtv() public {
        vm.prank(borrower);
        pool.depositCollateral(address(fund), 100_000e18);
        vm.prank(borrower);
        vm.expectRevert(LendingPool.Undercollateralized.selector);
        pool.borrow(85_000e6 + 1);
    }

    function test_Borrow_RevertsWithoutLiquidity() public {
        vm.prank(admin);
        fund.mint(borrower, 900_000e18);
        vm.prank(borrower);
        pool.depositCollateral(address(fund), 1_000_000e18);
        vm.prank(borrower);
        vm.expectRevert(LendingPool.NotEnoughLiquidity.selector);
        pool.borrow(500_001e6);
    }

    function test_Borrow_RevertsOnStalePrice() public {
        vm.prank(borrower);
        pool.depositCollateral(address(fund), 100_000e18);
        vm.warp(block.timestamp + 2 days + 1);
        vm.prank(borrower);
        vm.expectRevert(abi.encodeWithSelector(LendingPool.StalePrice.selector, address(fund)));
        pool.borrow(1e6);
    }

    function test_Borrow_RevertsWhenPaused() public {
        vm.prank(borrower);
        pool.depositCollateral(address(fund), 100_000e18);
        vm.prank(admin);
        pool.pause();
        vm.prank(borrower);
        vm.expectRevert(Pausable.EnforcedPause.selector);
        pool.borrow(1e6);
    }

    function test_Borrow_DisabledCollateralGivesNoNewPower() public {
        _open(100_000e18, 10_000e6);
        vm.prank(admin);
        pool.configureCollateral(address(fund), false, 8_500, 9_000, 300, 2 days, 0);
        vm.prank(borrower);
        vm.expectRevert(LendingPool.Undercollateralized.selector);
        pool.borrow(1e6);
        // existing position is still protected by the liquidation threshold
        assertGt(pool.healthFactor(borrower), 1e18);
    }

    // ================================================================ repaying

    function test_Repay_PartialAndFull() public {
        _open(100_000e18, 50_000e6);
        vm.prank(borrower);
        pool.repay(20_000e6, borrower);
        assertEq(pool.debtOf(borrower), 30_000e6);
        vm.prank(borrower);
        pool.repay(type(uint256).max, borrower);
        assertEq(pool.debtOf(borrower), 0);
        assertEq(pool.totalScaledDebt(), 0);
    }

    function test_Repay_OnBehalfOfAnotherUser() public {
        _open(100_000e18, 10_000e6);
        vm.prank(stranger);
        uint256 paid = pool.repay(type(uint256).max, borrower);
        assertEq(paid, 10_000e6);
        assertEq(pool.debtOf(borrower), 0);
    }

    function test_Repay_WorksWhilePaused() public {
        _open(100_000e18, 10_000e6);
        vm.prank(admin);
        pool.pause();
        vm.prank(borrower);
        pool.repay(type(uint256).max, borrower);
        assertEq(pool.debtOf(borrower), 0);
    }

    function test_Repay_RevertsWithoutApproval() public {
        _open(100_000e18, 10_000e6);
        vm.prank(borrower);
        usdc.approve(address(pool), 0);
        vm.prank(borrower);
        vm.expectRevert();
        pool.repay(1e6, borrower);
    }

    // ================================================================ liquidation

    function test_Liquidate_AfterNavDrop() public {
        _open(100_000e18, 85_000e6);
        _shock(0.9e8);
        uint256 hfBefore = pool.healthFactor(borrower);
        assertLt(hfBefore, 1e18);

        vm.prank(keeper);
        (uint256 repaid, uint256 seized) = pool.liquidate(borrower, address(fund), type(uint256).max);

        assertEq(repaid, 42_500e6); // close factor 50%
        assertApproxEqRel(seized, uint256(42_500e18) * 103 / 100 * 10 / 9, 1e9); // +3% bonus at $0.90
        assertEq(fund.balanceOf(keeper), seized);
        assertEq(pool.debtOf(borrower), 42_500e6);
        assertGt(pool.healthFactor(borrower), hfBefore);
    }

    function test_Liquidate_RevertsWhenHealthy() public {
        _open(100_000e18, 85_000e6);
        vm.prank(keeper);
        vm.expectRevert(LendingPool.Healthy.selector);
        pool.liquidate(borrower, address(fund), 1e6);
    }

    function test_Liquidate_RevertsForNonAllowlistedLiquidator() public {
        _open(100_000e18, 85_000e6);
        _shock(0.9e8);
        vm.prank(stranger);
        vm.expectRevert(abi.encodeWithSelector(RWAToken.NotAllowed.selector, stranger));
        pool.liquidate(borrower, address(fund), 10_000e6);
    }

    function test_Liquidate_SeizesAllWhenCollateralShort() public {
        _open(100_000e18, 85_000e6);
        _shock(0.3e8); // collateral worth 30k against 85k debt
        vm.prank(admin);
        pool.setCloseFactor(10_000);

        vm.prank(keeper);
        (uint256 repaid, uint256 seized) = pool.liquidate(borrower, address(fund), type(uint256).max);
        assertEq(seized, 100_000e18);
        assertApproxEqRel(repaid, uint256(30_000e6) * 100 / 103, 1e9);
        assertEq(pool.collateralOf(borrower, address(fund)), 0);
        assertGt(pool.debtOf(borrower), 0); // remaining bad debt stays visible
    }

    function test_Liquidate_RevertsWhenPaused() public {
        _open(100_000e18, 85_000e6);
        _shock(0.9e8);
        vm.prank(admin);
        pool.pause();
        vm.prank(keeper);
        vm.expectRevert(Pausable.EnforcedPause.selector);
        pool.liquidate(borrower, address(fund), 1e6);
    }

    // ================================================================ admin

    function test_WithdrawReserves_OnlyAdmin() public {
        _open(100_000e18, 80_000e6);
        vm.warp(block.timestamp + 365 days);
        pool.accrue();
        uint256 r = pool.reserves();
        assertGt(r, 0);

        vm.prank(stranger);
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, stranger, bytes32(0))
        );
        pool.withdrawReserves(stranger, r);

        vm.prank(admin);
        pool.withdrawReserves(admin, r);
        assertEq(usdc.balanceOf(admin), r);
        assertEq(pool.reserves(), 0);
    }

    function test_WithdrawReserves_RevertsAboveReserves() public {
        vm.prank(admin);
        vm.expectRevert(LendingPool.NotEnoughLiquidity.selector);
        pool.withdrawReserves(admin, 1);
    }

    function test_RiskConfig_RejectsUnsafeParameters() public {
        TestTRY other = new TestTRY(admin);
        vm.startPrank(admin);
        vm.expectRevert(LendingPool.BadConfig.selector); // LTV above threshold
        pool.listCollateral(address(other), AggregatorV3Interface(address(nav)), 9_500, 9_000, 300, 1 days, 0);
        vm.expectRevert(LendingPool.BadConfig.selector); // threshold x (1 + bonus) >= 100%
        pool.listCollateral(address(other), AggregatorV3Interface(address(nav)), 9_000, 9_500, 600, 1 days, 0);
        vm.expectRevert(LendingPool.BadConfig.selector); // the borrowed asset itself
        pool.listCollateral(address(usdc), AggregatorV3Interface(address(nav)), 5_000, 6_000, 300, 1 days, 0);
        vm.stopPrank();
    }

    function test_RiskConfig_OnlyRiskRole() public {
        vm.prank(stranger);
        vm.expectRevert();
        pool.setCloseFactor(10_000);
        vm.prank(stranger);
        vm.expectRevert();
        nav.publish(1);
    }

    // ================================================================ fuzz

    function testFuzz_BorrowWithinLtvStaysHealthy(uint256 collateral, uint256 pct) public {
        collateral = bound(collateral, 1e18, 100_000e18);
        pct = bound(pct, 1, 100);
        uint256 amount = collateral * 85 / 100 / 1e12 * pct / 100;
        vm.assume(amount > 0);
        _open(collateral, amount);
        assertGe(pool.healthFactor(borrower), 1e18);
    }

    function testFuzz_TotalAssetsNeverDecreaseWithTime(uint256 amount, uint256 elapsed) public {
        amount = bound(amount, 1e6, 85_000e6);
        elapsed = bound(elapsed, 1, 3 * 365 days);
        _open(100_000e18, amount);
        uint256 before = pool.totalAssets();
        vm.warp(block.timestamp + elapsed);
        assertGe(pool.totalAssets(), before);
        assertGe(pool.debtOf(borrower), amount);
    }

    function testFuzz_RepayNeverLeavesDustAfterFullRepay(uint256 amount, uint256 elapsed) public {
        amount = bound(amount, 1e6, 85_000e6);
        elapsed = bound(elapsed, 0, 365 days);
        _open(100_000e18, amount);
        vm.warp(block.timestamp + elapsed);
        _shock(ONE_DOLLAR);
        vm.prank(admin);
        usdc.mint(borrower, 20_000e6);
        vm.prank(borrower);
        pool.repay(type(uint256).max, borrower);
        assertEq(pool.scaledDebtOf(borrower), 0);
        vm.prank(borrower);
        pool.withdrawCollateral(address(fund), type(uint256).max);
        assertEq(fund.balanceOf(borrower), 100_000e18);
    }
}
