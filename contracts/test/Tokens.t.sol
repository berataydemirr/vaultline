// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {RWAToken} from "../src/RWAToken.sol";
import {NavOracle} from "../src/NavOracle.sol";
import {TestTRY} from "../src/TestTRY.sol";

contract RWATokenTest is Test {
    RWAToken fund;
    address admin = makeAddr("admin");
    address alice = makeAddr("alice");
    address bob = makeAddr("bob");

    function setUp() public {
        fund = new RWAToken("Fund", "FND", admin, 100_000e18);
        vm.startPrank(admin);
        fund.setAllowed(alice, true);
        fund.mint(alice, 1_000e18);
        vm.stopPrank();
    }

    function test_Transfer_BetweenAllowlisted() public {
        vm.prank(admin);
        fund.setAllowed(bob, true);
        vm.prank(alice);
        fund.transfer(bob, 100e18);
        assertEq(fund.balanceOf(bob), 100e18);
    }

    function test_Transfer_RevertsToNonAllowlisted() public {
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(RWAToken.NotAllowed.selector, bob));
        fund.transfer(bob, 1e18);
    }

    function test_Transfer_RevertsFromRevokedSender() public {
        vm.startPrank(admin);
        fund.setAllowed(bob, true);
        fund.setAllowed(alice, false);
        vm.stopPrank();
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(RWAToken.NotAllowed.selector, alice));
        fund.transfer(bob, 1e18);
    }

    function test_Mint_OnlyIssuer() public {
        vm.prank(alice);
        vm.expectRevert();
        fund.mint(alice, 1);
    }

    function test_Burn_IssuerCanBurnFromRevoked() public {
        vm.startPrank(admin);
        fund.setAllowed(alice, false);
        fund.burn(alice, 1_000e18);
        vm.stopPrank();
        assertEq(fund.balanceOf(alice), 0);
    }

    function test_DemoOnboard_OncePerAddress() public {
        vm.prank(admin);
        fund.setDemoMode(true);
        vm.prank(bob);
        fund.demoOnboard();
        assertTrue(fund.isAllowed(bob));
        assertEq(fund.balanceOf(bob), fund.DEMO_ALLOCATION());
        vm.prank(bob);
        vm.expectRevert(RWAToken.AlreadyOnboarded.selector);
        fund.demoOnboard();
    }

    function test_DemoOnboard_RevertsWhenOff() public {
        vm.prank(bob);
        vm.expectRevert(RWAToken.DemoModeOff.selector);
        fund.demoOnboard();
    }
}

contract NavOracleTest is Test {
    function test_PublishAndRead() public {
        NavOracle nav = new NavOracle("NAV", 1e8, address(this));
        vm.warp(block.timestamp + 100);
        nav.publish(1.01e8);
        (uint80 id, int256 answer,, uint256 updatedAt,) = nav.latestRoundData();
        assertEq(id, 2);
        assertEq(answer, 1.01e8);
        assertEq(updatedAt, block.timestamp);
        (, int256 first,,,) = nav.getRoundData(1);
        assertEq(first, 1e8);
    }

    function test_RevertsOnNonPositive() public {
        NavOracle nav = new NavOracle("NAV", 1e8, address(this));
        vm.expectRevert(NavOracle.NonPositiveAnswer.selector);
        nav.publish(0);
    }
}

contract TestTRYTest is Test {
    function test_Faucet_Cooldown() public {
        vm.warp(1_800_000_000);
        TestTRY usdc = new TestTRY(address(this));
        address user = makeAddr("user");
        vm.prank(user);
        usdc.faucet();
        assertEq(usdc.balanceOf(user), 100_000e6);
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(TestTRY.FaucetCoolingDown.selector, block.timestamp + 1 hours));
        usdc.faucet();
        vm.warp(block.timestamp + 1 hours);
        vm.prank(user);
        usdc.faucet();
        assertEq(usdc.balanceOf(user), 200_000e6);
    }

    function test_Mint_OnlyOwner() public {
        TestTRY usdc = new TestTRY(address(this));
        vm.prank(makeAddr("x"));
        vm.expectRevert();
        usdc.mint(address(1), 1);
    }
}
