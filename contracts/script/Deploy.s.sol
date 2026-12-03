// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Script, console2} from "forge-std/Script.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

import {LendingPool} from "../src/LendingPool.sol";
import {RWAToken} from "../src/RWAToken.sol";
import {GoldToken} from "../src/GoldToken.sol";
import {NavOracle} from "../src/NavOracle.sol";
import {ComposedOracle} from "../src/ComposedOracle.sol";
import {TestTRY} from "../src/TestTRY.sol";

/// @notice Deploys Vaultline: a bank-run TL credit line against a household's gold, money-market fund
///         shares and AVAX. Use script/deploy.sh rather than calling this directly.
///         Writes addresses to deployments/<chainId>.json.
contract Deploy is Script {
    // Avalanche Fuji. Read on chain: WAVAX symbol() and the feed's description() = "AVAX / USD".
    address constant FUJI_WAVAX = 0xd00ae08403B9bbb9124bB305C09058E32C39A48c;
    address constant FUJI_AVAX_USD = 0x5498BB86BC934c8D34FDA08E81D444153d0D06aD;

    // Demo prices, 8 decimals. Published by the deployer on testnet; declared as mocks in the README.
    int256 constant GOLD_TRY_PER_GRAM = 6_000e8;
    int256 constant PPF_NAV_TRY = 1e8;
    int256 constant USD_TRY = 50.67e8; // Bloomberg HT, 26 Nov 2026 free-market rate

    uint256 constant GOLD_RESERVE = 1_000_000e18; // attested grams held by the custodian
    uint256 constant TREASURY_LIQUIDITY = 10_000_000e6; // tTRY the bank's treasury lends out

    struct Out {
        TestTRY tl;
        GoldToken gold;
        RWAToken fund;
        NavOracle goldOracle;
        NavOracle navOracle;
        NavOracle usdTryOracle;
        ComposedOracle avaxTryOracle;
        LendingPool pool;
        address wavax;
        address avaxUsdFeed;
    }

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(pk);
        console2.log("deployer", deployer, "chain", block.chainid);

        vm.startBroadcast(pk);
        Out memory o = _deploy(deployer);
        vm.stopBroadcast();

        _write(o, deployer);
    }

    function _deploy(address deployer) internal returns (Out memory o) {
        o.tl = new TestTRY(deployer);
        o.gold = new GoldToken("Digital Gold (BiGA test)", "tGOLD", deployer, 100e18); // 100 g per onboarding
        o.fund = new RWAToken("Money Market Fund Share (test)", "tPPF", deployer, 500_000e18);
        o.goldOracle = new NavOracle("XAU / TRY per gram", GOLD_TRY_PER_GRAM, deployer);
        o.navOracle = new NavOracle("tPPF / TRY NAV", PPF_NAV_TRY, deployer);
        o.usdTryOracle = new NavOracle("USD / TRY", USD_TRY, deployer);

        // AVAX priced by the live Chainlink feed on Fuji; a mintable stand-in and a $6 feed on a local chain.
        if (block.chainid == 43113) {
            (o.wavax, o.avaxUsdFeed) = (FUJI_WAVAX, FUJI_AVAX_USD);
        } else {
            o.wavax = address(new LocalWAVAX());
            o.avaxUsdFeed = address(new NavOracle("AVAX / USD (local)", 6e8, deployer));
        }
        o.avaxTryOracle = new ComposedOracle(AggregatorV3Interface(o.avaxUsdFeed), o.usdTryOracle, "AVAX / TRY");

        o.pool = new LendingPool(IERC20Metadata(address(o.tl)), "Vaultline tTRY", "vlTRY", deployer);

        // TL credit costs: 30% base, rising to 42% at the 80% kink. Card debt in Turkey runs higher.
        o.pool.setRateModel(LendingPool.RateModel({baseRate: 0.3e18, slope1: 0.12e18, slope2: 1e18, kink: 0.8e18}));
        // Gold: 75% LTV (the share Ziraat lends against warehouse receipts), liquidation at 85%, 5% bonus.
        o.pool.listCollateral(address(o.gold), o.goldOracle, 7_500, 8_500, 500, 3 days, 0);
        // Money-market fund share: barely moves, so 85/90 with a 3% bonus.
        o.pool.listCollateral(address(o.fund), o.navOracle, 8_500, 9_000, 300, 3 days, 0);
        // AVAX: volatile, 50/65 with a 10% bonus. Stale if either Chainlink or USD/TRY is older than 3 days.
        o.pool.listCollateral(o.wavax, o.avaxTryOracle, 5_000, 6_500, 1_000, 3 days, 0);

        // Custodian attests the gold it holds before any token exists.
        o.gold.attestReserve(GOLD_RESERVE, "Testnet attestation by the deployer acting as custodian (mock)");

        // Testnet onboarding on; the pool and the deployer (the bank's liquidation desk) are allowlisted.
        o.gold.setDemoMode(true);
        o.fund.setDemoMode(true);
        o.gold.setAllowed(address(o.pool), true);
        o.fund.setAllowed(address(o.pool), true);
        o.gold.setAllowed(deployer, true);
        o.fund.setAllowed(deployer, true);

        o.tl.mint(deployer, TREASURY_LIQUIDITY * 2);
        o.tl.approve(address(o.pool), type(uint256).max);
        o.pool.deposit(TREASURY_LIQUIDITY, deployer);
    }

    function _write(Out memory o, address deployer) internal {
        string memory k = "deployment";
        vm.serializeUint(k, "chainId", block.chainid);
        vm.serializeAddress(k, "deployer", deployer);
        vm.serializeAddress(k, "tl", address(o.tl));
        vm.serializeAddress(k, "gold", address(o.gold));
        vm.serializeAddress(k, "fund", address(o.fund));
        vm.serializeAddress(k, "goldOracle", address(o.goldOracle));
        vm.serializeAddress(k, "navOracle", address(o.navOracle));
        vm.serializeAddress(k, "usdTryOracle", address(o.usdTryOracle));
        vm.serializeAddress(k, "avaxTryOracle", address(o.avaxTryOracle));
        vm.serializeAddress(k, "wavax", o.wavax);
        vm.serializeAddress(k, "avaxUsdFeed", o.avaxUsdFeed);
        string memory json = vm.serializeAddress(k, "pool", address(o.pool));
        vm.writeJson(json, string.concat("deployments/", vm.toString(block.chainid), ".json"));
    }
}

/// @dev Local-only WAVAX stand-in; never deployed to Fuji.
contract LocalWAVAX is ERC20("Local Wrapped AVAX", "WAVAX") {
    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }
}
