// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title NavOracle
/// @notice Net asset value per fund share, published by the fund administrator.
/// @dev Implements Chainlink's AggregatorV3Interface so the pool cannot tell it apart from a
///      Chainlink feed; switching to a Chainlink NAV / SmartData feed is a config change.
///      Prices use 8 decimals, like Chainlink USD feeds.
contract NavOracle is AggregatorV3Interface, Ownable {
    struct Round {
        int256 answer;
        uint64 updatedAt;
    }

    uint8 public constant override decimals = 8;
    uint256 public constant override version = 1;
    string public override description;

    uint80 public latestRoundId;
    mapping(uint80 roundId => Round) private _rounds;

    event NavPublished(uint80 indexed roundId, int256 answer, uint256 updatedAt);

    error NonPositiveAnswer();
    error UnknownRound(uint80 roundId);

    constructor(string memory description_, int256 initialNav, address owner_) Ownable(owner_) {
        description = description_;
        _publish(initialNav);
    }

    function publish(int256 nav) external onlyOwner {
        _publish(nav);
    }

    function _publish(int256 nav) private {
        if (nav <= 0) revert NonPositiveAnswer();
        uint80 id = ++latestRoundId;
        _rounds[id] = Round({answer: nav, updatedAt: uint64(block.timestamp)});
        emit NavPublished(id, nav, block.timestamp);
    }

    function getRoundData(uint80 roundId)
        external
        view
        override
        returns (uint80, int256, uint256, uint256, uint80)
    {
        Round memory r = _rounds[roundId];
        if (r.updatedAt == 0) revert UnknownRound(roundId);
        return (roundId, r.answer, r.updatedAt, r.updatedAt, roundId);
    }

    function latestRoundData() external view override returns (uint80, int256, uint256, uint256, uint80) {
        uint80 id = latestRoundId;
        Round memory r = _rounds[id];
        return (id, r.answer, r.updatedAt, r.updatedAt, id);
    }
}
