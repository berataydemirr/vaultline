// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title TestTRY
/// @notice Testnet stand-in for a bank-issued tokenized Turkish lira deposit (or a future Digital TL).
///         Declared as a mock in the README (section 13). It is not a stablecoin anyone can buy: on a
///         real deployment the bank mints it 1:1 against TL held in the customer's deposit account.
/// @dev 6 decimals. Anyone can draw from the faucet once per hour; the owner mints to seed the treasury.
contract TestTRY is ERC20, Ownable {
    uint256 public constant FAUCET_AMOUNT = 100_000e6;
    uint256 public constant FAUCET_COOLDOWN = 1 hours;

    mapping(address account => uint256) public nextFaucetAt;

    error FaucetCoolingDown(uint256 availableAt);

    constructor(address owner_) ERC20("Test TL Deposit Token", "tTRY") Ownable(owner_) {}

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
