// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

/// @title RWAToken
/// @notice A permissioned share of a tokenized fund (e.g. a money-market fund).
/// @dev Every balance change outside mint/burn requires both parties to be on the issuer's
///      allowlist, the same rule real security tokens (DS-Token, BUIDL) enforce. A lending pool
///      that accepts this token as collateral must itself be allowlisted, and so must anyone
///      who receives it in a liquidation.
contract RWAToken is ERC20, AccessControl {
    bytes32 public constant ISSUER_ROLE = keccak256("ISSUER_ROLE");
    bytes32 public constant COMPLIANCE_ROLE = keccak256("COMPLIANCE_ROLE");

    /// @notice Tokens handed out by the testnet self-onboarding flow.
    uint256 public immutable DEMO_ALLOCATION;

    /// @notice When true, anyone may call {demoOnboard} once. Testnet only; off by default.
    bool public demoMode;

    mapping(address account => bool) public isAllowed;
    mapping(address account => bool) public hasOnboarded;

    event AllowlistSet(address indexed account, bool allowed);
    event DemoModeSet(bool enabled);

    error NotAllowed(address account);
    error DemoModeOff();
    error AlreadyOnboarded();

    constructor(string memory name_, string memory symbol_, address admin, uint256 demoAllocation)
        ERC20(name_, symbol_)
    {
        DEMO_ALLOCATION = demoAllocation;
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(ISSUER_ROLE, admin);
        _grantRole(COMPLIANCE_ROLE, admin);
    }

    // ------------------------------------------------------------ compliance

    function setAllowed(address account, bool allowed) public onlyRole(COMPLIANCE_ROLE) {
        isAllowed[account] = allowed;
        emit AllowlistSet(account, allowed);
    }

    function setAllowedMany(address[] calldata accounts, bool allowed) external onlyRole(COMPLIANCE_ROLE) {
        for (uint256 i; i < accounts.length; ++i) {
            setAllowed(accounts[i], allowed);
        }
    }

    function setDemoMode(bool enabled) external onlyRole(DEFAULT_ADMIN_ROLE) {
        demoMode = enabled;
        emit DemoModeSet(enabled);
    }

    /// @notice Whether a transfer between two addresses would pass the compliance check.
    function canTransfer(address from, address to) external view returns (bool) {
        return (from == address(0) || isAllowed[from]) && (to == address(0) || isAllowed[to]);
    }

    // ------------------------------------------------------------ issuance

    function mint(address to, uint256 amount) external onlyRole(ISSUER_ROLE) {
        _mint(to, amount);
    }

    function burn(address from, uint256 amount) external onlyRole(ISSUER_ROLE) {
        _burn(from, amount);
    }

    /// @notice Testnet stand-in for the issuer's KYC: allowlists the caller and mints demo shares.
    function demoOnboard() external {
        if (!demoMode) revert DemoModeOff();
        if (hasOnboarded[msg.sender]) revert AlreadyOnboarded();
        hasOnboarded[msg.sender] = true;
        isAllowed[msg.sender] = true;
        emit AllowlistSet(msg.sender, true);
        _mint(msg.sender, DEMO_ALLOCATION);
    }

    // ------------------------------------------------------------ transfer hook

    /// @dev Mint and burn are issuer-only, so they skip the check on the zero-address side; this lets
    ///      the issuer force-redeem shares from a holder whose KYC was revoked.
    function _update(address from, address to, uint256 value) internal virtual override {
        if (from != address(0) && to != address(0) && !isAllowed[from]) revert NotAllowed(from);
        if (to != address(0) && !isAllowed[to]) revert NotAllowed(to);
        super._update(from, to, value);
    }
}
