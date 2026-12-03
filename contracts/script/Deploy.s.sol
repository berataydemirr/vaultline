// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Script, console2} from "forge-std/Script.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

import {LendingPool} from "../src/LendingPool.sol";
import {RWAToken} from "../src/RWAToken.sol";
import {NavOracle} from "../src/NavOracle.sol";
import {TestUSDC} from "../src/TestUSDC.sol";

/// @notice Deploys Vaultline and seeds lender liquidity. Use script/deploy.sh rather than calling this directly.
/// Writes addresses to deployments/<chainId>.json.
contract Deploy is Script {
    // Avalanche Fuji. Both read on chain 2026-12-01: WAVAX symbol() and the feed's description() = "AVAX / USD".
    address constant FUJI_WAVAX = 0xd00ae08403B9bbb9124bB305C09058E32C39A48c;
    address constant FUJI_AVAX_USD = 0x5498BB86BC934c8D34FDA08E81D444153d0D06aD;

    uint256 constant SEED_LIQUIDITY = 250_000e6;

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(pk);
        console2.log("deployer", deployer, "chain", block.chainid);

        vm.startBroadcast(pk);

        TestUSDC usdc = new TestUSDC(deployer);
        RWAToken fund = new RWAToken("Tokenized Treasury MMF", "tMMF", deployer);
        NavOracle nav = new NavOracle("tMMF / USD NAV", 1e8, deployer);
        LendingPool pool = new LendingPool(IERC20Metadata(address(usdc)), "Vaultline tUSDC", "vlUSDC", deployer);

        // Tokenized MMF share: low volatility, NAV published daily.
        pool.listCollateral(address(fund), AggregatorV3Interface(address(nav)), 8_500, 9_000, 300, 2 days, 0);

        // WAVAX priced by Chainlink on Fuji; a mintable stand-in and a $25 NavOracle on a local chain.
        (address wavax, address avaxFeed) = block.chainid == 43113
            ? (FUJI_WAVAX, FUJI_AVAX_USD)
            : (address(new LocalWAVAX()), address(new NavOracle("AVAX / USD (local)", 25e8, deployer)));
        pool.listCollateral(wavax, AggregatorV3Interface(avaxFeed), 6_000, 7_000, 800, 1 days, 0);

        // Testnet onboarding on; the pool and the deployer (demo liquidator) are allowlisted.
        fund.setDemoMode(true);
        fund.setAllowed(address(pool), true);
        fund.setAllowed(deployer, true);

        usdc.mint(deployer, SEED_LIQUIDITY * 2);
        usdc.approve(address(pool), type(uint256).max);
        pool.deposit(SEED_LIQUIDITY, deployer);

        vm.stopBroadcast();

        string memory k = "deployment";
        vm.serializeUint(k, "chainId", block.chainid);
        vm.serializeAddress(k, "deployer", deployer);
        vm.serializeAddress(k, "usdc", address(usdc));
        vm.serializeAddress(k, "fund", address(fund));
        vm.serializeAddress(k, "navOracle", address(nav));
        vm.serializeAddress(k, "wavax", wavax);
        vm.serializeAddress(k, "avaxUsdFeed", avaxFeed);
        string memory json = vm.serializeAddress(k, "pool", address(pool));
        vm.writeJson(json, string.concat("deployments/", vm.toString(block.chainid), ".json"));
    }
}

/// @dev Local-only WAVAX stand-in; never deployed to Fuji.
contract LocalWAVAX is ERC20("Local Wrapped AVAX", "WAVAX") {
    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }
}
