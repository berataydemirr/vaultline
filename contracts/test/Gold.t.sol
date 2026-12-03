// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

import {GoldToken} from "../src/GoldToken.sol";
import {RWAToken} from "../src/RWAToken.sol";
import {NavOracle} from "../src/NavOracle.sol";
import {ComposedOracle} from "../src/ComposedOracle.sol";
import {LendingPool} from "../src/LendingPool.sol";
import {TestTRY} from "../src/TestTRY.sol";

contract GoldTokenTest is Test {
    GoldToken gold;
    address admin = makeAddr("admin");
    address alice = makeAddr("alice");
    address bob = makeAddr("bob");

    function setUp() public {
        gold = new GoldToken("Digital Gold (BiGA test)", "tGOLD", admin, 100e18);
        vm.prank(admin);
        gold.attestReserve(1_000e18, "ipfs://report-1");
    }

    function test_Attest_RecordsReserve() public view {
        assertEq(gold.reserveGrams(), 1_000e18);
        assertEq(gold.reserveReport(), "ipfs://report-1");
        assertEq(gold.reserveUpdatedAt(), block.timestamp);
        assertTrue(gold.isFullyBacked());
        assertEq(gold.backingRatio(), type(uint256).max);
    }

    function test_Attest_OnlyCustodian() public {
        vm.prank(alice);
        vm.expectRevert();
        gold.attestReserve(1e30, "fake");
    }

    function test_Mint_UpToReserve() public {
        vm.startPrank(admin);
        gold.setAllowed(alice, true);
        gold.mint(alice, 1_000e18);
        vm.expectRevert(abi.encodeWithSelector(GoldToken.ExceedsReserve.selector, 1_000e18 + 1, 1_000e18));
        gold.mint(alice, 1);
        vm.stopPrank();
        assertEq(gold.backingRatio(), 1e18);
    }

    function test_DemoOnboard_RespectsReserve() public {
        vm.prank(admin);
        gold.attestReserve(150e18, "r2");
        vm.prank(admin);
        gold.setDemoMode(true);
        vm.prank(alice);
        gold.demoOnboard();
        assertEq(gold.balanceOf(alice), 100e18);
        vm.prank(bob);
        vm.expectRevert(abi.encodeWithSelector(GoldToken.ExceedsReserve.selector, 200e18, 150e18));
        gold.demoOnboard();
    }

    function test_ReserveShortfall_IsVisibleAndBlocksMints() public {
        vm.startPrank(admin);
        gold.setAllowed(alice, true);
        gold.mint(alice, 800e18);
        gold.attestReserve(400e18, "shortfall"); // custodian reports a loss
        vm.stopPrank();
        assertFalse(gold.isFullyBacked());
        assertEq(gold.backingRatio(), 0.5e18);
        vm.prank(admin);
        vm.expectRevert();
        gold.mint(alice, 1);
    }

    function test_Burn_FreesReserveRoom() public {
        vm.startPrank(admin);
        gold.setAllowed(alice, true);
        gold.mint(alice, 1_000e18);
        gold.burn(alice, 10e18);
        gold.mint(alice, 10e18);
        vm.stopPrank();
        assertEq(gold.totalSupply(), 1_000e18);
    }

    function test_Transfer_StillPermissioned() public {
        vm.startPrank(admin);
        gold.setAllowed(alice, true);
        gold.mint(alice, 10e18);
        vm.stopPrank();
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(RWAToken.NotAllowed.selector, bob));
        gold.transfer(bob, 1e18);
    }
}

/// @dev Minimal Chainlink-style feed with configurable decimals for oracle tests.
contract MockFeed is AggregatorV3Interface {
    uint8 public immutable override decimals;
    int256 public answer;
    uint256 public updatedAt;

    constructor(uint8 d, int256 a) {
        decimals = d;
        set(a, block.timestamp);
    }

    function set(int256 a, uint256 at) public {
        answer = a;
        updatedAt = at;
    }

    function description() external pure override returns (string memory) {
        return "mock";
    }

    function version() external pure override returns (uint256) {
        return 1;
    }

    function getRoundData(uint80) external view override returns (uint80, int256, uint256, uint256, uint80) {
        return (1, answer, updatedAt, updatedAt, 1);
    }

    function latestRoundData() external view override returns (uint80, int256, uint256, uint256, uint80) {
        return (7, answer, updatedAt, updatedAt, 7);
    }
}

contract ComposedOracleTest is Test {
    function setUp() public {
        vm.warp(1_800_000_000);
    }

    function test_Multiplies_EightDecimals() public {
        MockFeed avaxUsd = new MockFeed(8, 5.97792766e8);
        MockFeed usdTry = new MockFeed(8, 50.67e8);
        ComposedOracle o = new ComposedOracle(avaxUsd, usdTry, "AVAX / TRY");
        (uint80 id, int256 p,,,) = o.latestRoundData();
        assertEq(id, 7);
        assertEq(p, 302_901_594_53); // 5.97792766 * 50.67 = 302.90159453 TRY
        assertEq(o.decimals(), 8);
    }

    function test_MixedDecimals() public {
        MockFeed a = new MockFeed(18, 2e18);
        MockFeed b = new MockFeed(6, 3e6);
        ComposedOracle o = new ComposedOracle(a, b, "x");
        (, int256 p,,,) = o.latestRoundData();
        assertEq(p, 6e8);
    }

    function test_UsesOlderTimestamp() public {
        MockFeed a = new MockFeed(8, 1e8);
        MockFeed b = new MockFeed(8, 1e8);
        a.set(1e8, block.timestamp - 3 days);
        ComposedOracle o = new ComposedOracle(a, b, "x");
        (,,, uint256 at,) = o.latestRoundData();
        assertEq(at, block.timestamp - 3 days);
    }

    function test_RevertsOnBadInput() public {
        MockFeed a = new MockFeed(8, 1e8);
        MockFeed b = new MockFeed(8, 1e8);
        ComposedOracle o = new ComposedOracle(a, b, "x");
        b.set(0, block.timestamp);
        vm.expectRevert(ComposedOracle.NonPositiveInput.selector);
        o.latestRoundData();
        vm.expectRevert(ComposedOracle.HistoricalRoundsUnsupported.selector);
        o.getRoundData(1);
    }
}

/// @notice The product scenario end to end: a household borrows TL against gold, gold drops, a
///         permissioned liquidator steps in. Prices are TRY with 8 decimals, debt is tTRY (6 dp).
contract GoldLoanScenarioTest is Test {
    LendingPool pool;
    GoldToken gold;
    NavOracle goldTry;
    TestTRY tl;
    address bank = makeAddr("bank");
    address ayse = makeAddr("ayse");
    address desk = makeAddr("desk"); // bank's allowlisted liquidation desk
    address stale = makeAddr("stale");

    function setUp() public {
        vm.warp(1_800_000_000);
        tl = new TestTRY(bank);
        gold = new GoldToken("Digital Gold", "tGOLD", bank, 100e18);
        goldTry = new NavOracle("XAU / TRY per gram", 6_000e8, bank);
        pool = new LendingPool(IERC20Metadata(address(tl)), "Vaultline tTRY", "vlTRY", bank);

        vm.startPrank(bank);
        pool.listCollateral(address(gold), goldTry, 7_500, 8_500, 500, 3 days, 0);
        pool.setRateModel(LendingPool.RateModel({baseRate: 0.3e18, slope1: 0.12e18, slope2: 1e18, kink: 0.8e18}));
        gold.attestReserve(10_000e18, "r");
        gold.setDemoMode(true);
        gold.setAllowed(address(pool), true);
        gold.setAllowed(desk, true);
        tl.mint(bank, 10_000_000e6);
        tl.mint(desk, 1_000_000e6);
        tl.approve(address(pool), type(uint256).max);
        pool.deposit(10_000_000e6, bank);
        vm.stopPrank();

        vm.prank(desk);
        tl.approve(address(pool), type(uint256).max);
    }

    function test_BorrowAgainstGold_ThenLiquidateOnDrop() public {
        vm.startPrank(ayse);
        gold.demoOnboard(); // 100 g
        gold.approve(address(pool), type(uint256).max);
        pool.depositCollateral(address(gold), 100e18); // 600,000 TRY of gold
        assertEq(pool.availableToBorrow(ayse), 450_000e6); // 75% LTV
        pool.borrow(440_000e6);
        vm.stopPrank();
        assertEq(tl.balanceOf(ayse), 440_000e6);

        // Health factor = 600k * 85% / 440k = 1.159
        assertApproxEqAbs(pool.healthFactor(ayse), 1.159e18, 0.001e18);

        // Gold falls 15% -> HF below 1
        vm.prank(bank);
        goldTry.publish(5_100e8);
        assertLt(pool.healthFactor(ayse), 1e18);

        vm.prank(desk);
        (uint256 repaid, uint256 seized) = pool.liquidate(ayse, address(gold), type(uint256).max);
        assertEq(repaid, 220_000e6); // 50% close factor
        // seized = 220,000 * 1.05 / 5,100 = 45.294... g
        assertApproxEqAbs(seized, 45.294117e18, 0.000001e18);
        assertGt(pool.healthFactor(ayse), 1e18);
        assertEq(gold.balanceOf(desk), seized);
    }

    function test_Liquidation_RequiresAllowlistedLiquidator() public {
        vm.startPrank(ayse);
        gold.demoOnboard();
        gold.approve(address(pool), type(uint256).max);
        pool.depositCollateral(address(gold), 100e18);
        pool.borrow(440_000e6);
        vm.stopPrank();
        vm.prank(bank);
        goldTry.publish(5_100e8);

        vm.prank(bank);
        tl.mint(stale, 1_000_000e6);
        vm.startPrank(stale);
        tl.approve(address(pool), type(uint256).max);
        vm.expectRevert(abi.encodeWithSelector(RWAToken.NotAllowed.selector, stale));
        pool.liquidate(ayse, address(gold), type(uint256).max);
        vm.stopPrank();
    }

    function test_InterestAccrues_AtTlRates() public {
        vm.startPrank(ayse);
        gold.demoOnboard();
        gold.approve(address(pool), type(uint256).max);
        pool.depositCollateral(address(gold), 100e18);
        pool.borrow(100_000e6);
        vm.stopPrank();
        vm.warp(block.timestamp + 365 days);
        uint256 debt = pool.debtOf(ayse);
        // utilization ~1% -> ~30% APR (continuous per-second accrual compounds slightly above)
        assertGt(debt, 129_000e6);
        assertLt(debt, 137_000e6);
    }
}
