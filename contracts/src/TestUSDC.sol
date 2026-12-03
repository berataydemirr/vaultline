// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title TestUSDC
/// @notice 6-decimal test stablecoin for Fuji. Declared as a mock in the README (section 13).
/// @dev Anyone can draw from the faucet once per hour; the owner can mint to seed liquidity.
contract TestUSDC is ERC20, Ownable {
    uint256 public constant FAUCET_AMOUNT = 10_000e6;
    uint256 public constant FAUCET_COOLDOWN = 1 hours;

    mapping(address account => uint256) public nextFaucetAt;

    error FaucetCoolingDown(uint256 availableAt);

    constructor(address owner_) ERC20("Test USD Coin", "tUSDC") Ownable(owner_) {}

    function decimals() public pure override returns (uint8) {
        return 6;
    }

    function faucet() external {
        uint256 at = nextFaucetAt[msg.sender];
        if (block.timestamp < at) revert FaucetCoolingDown(at);
        nextFaucetAt[msg.sender] = block.timestamp + FAUCET_COOLDOWN;
        _mint(msg.sender, FAUCET_AMOUNT);
    }

    function mint(address to, uint256 amount) external onlyOwner {
        _mint(to, amount);
    }
}
