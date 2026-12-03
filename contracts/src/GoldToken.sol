// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {RWAToken} from "./RWAToken.sol";

/// @title GoldToken
/// @notice A permissioned digital gold token, 1 token = 1 gram of physical gold held by a custodian.
///         Testnet stand-in for Takasbank's BiGA (gold held at the Turkish Mint, Darphane).
/// @dev Proof of reserve: the custodian attests how many grams it holds, and the token can never be
///      minted past that number. Anyone can read `reserveGrams` and `totalSupply` and check the
///      backing on chain. Transfers keep the allowlist rule inherited from RWAToken.
contract GoldToken is RWAToken {
    bytes32 public constant CUSTODIAN_ROLE = keccak256("CUSTODIAN_ROLE");

    /// @notice Grams of gold the custodian attests it holds, 18 decimals (same as the token).
    uint256 public reserveGrams;
    /// @notice When the custodian last attested.
    uint256 public reserveUpdatedAt;
    /// @notice Where the attestation can be checked off chain (an audit report or custodian statement).
    string public reserveReport;

    event ReserveAttested(uint256 grams, uint256 supply, string report);

    error ExceedsReserve(uint256 supplyAfterMint, uint256 reserve);

    constructor(string memory name_, string memory symbol_, address admin, uint256 demoAllocation)
        RWAToken(name_, symbol_, admin, demoAllocation)
    {
        _grantRole(CUSTODIAN_ROLE, admin);
    }

    /// @notice Custodian publishes how much gold it holds. A reserve below supply is allowed (it is the
    ///         truth and must be visible), but it blocks every new mint until the backing is restored.
    function attestReserve(uint256 grams, string calldata report) external onlyRole(CUSTODIAN_ROLE) {
        reserveGrams = grams;
        reserveUpdatedAt = block.timestamp;
        reserveReport = report;
        emit ReserveAttested(grams, totalSupply(), report);
    }

    /// @notice True when every token in circulation is covered by attested gold.
    function isFullyBacked() external view returns (bool) {
        return totalSupply() <= reserveGrams;
    }

    /// @notice Attested reserve divided by supply, WAD (1e18 = 100%). Max uint when nothing is minted.
    function backingRatio() external view returns (uint256) {
        uint256 supply = totalSupply();
        return supply == 0 ? type(uint256).max : reserveGrams * 1e18 / supply;
    }

    /// @dev Every mint path (issuer mint and demo onboarding) goes through here.
    function _update(address from, address to, uint256 value) internal override {
        if (from == address(0)) {
            uint256 after_ = totalSupply() + value;
            if (after_ > reserveGrams) revert ExceedsReserve(after_, reserveGrams);
        }
        super._update(from, to, value);
    }
}
