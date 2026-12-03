// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

/// @title ComposedOracle
/// @notice Multiplies two feeds into one price, e.g. Chainlink AVAX/USD x USD/TRY = AVAX/TRY.
/// @dev Reports 8 decimals. The timestamp is the older of the two inputs, so the pool's staleness check
///      fails as soon as either source goes stale. Non-positive inputs make the read revert.
contract ComposedOracle is AggregatorV3Interface {
    uint8 public constant override decimals = 8;
    uint256 public constant override version = 1;
    string public override description;

    AggregatorV3Interface public immutable base; // e.g. AVAX / USD
    AggregatorV3Interface public immutable quote; // e.g. USD / TRY
    uint256 private immutable _divisor;

    error NonPositiveInput();
    error HistoricalRoundsUnsupported();

    constructor(AggregatorV3Interface base_, AggregatorV3Interface quote_, string memory description_) {
        base = base_;
        quote = quote_;
        description = description_;
        // price8 = a * b * 1e8 / (10^aDec * 10^bDec)
        _divisor = 10 ** (uint256(base_.decimals()) + quote_.decimals());
    }

    function latestRoundData() external view override returns (uint80, int256, uint256, uint256, uint80) {
        (uint80 roundId, int256 a,, uint256 aAt,) = base.latestRoundData();
        (, int256 b,, uint256 bAt,) = quote.latestRoundData();
        if (a <= 0 || b <= 0) revert NonPositiveInput();
        int256 answer = int256(uint256(a) * uint256(b) * 1e8 / _divisor);
        uint256 updatedAt = aAt < bAt ? aAt : bAt;
        return (roundId, answer, updatedAt, updatedAt, roundId);
    }

    function getRoundData(uint80) external pure override returns (uint80, int256, uint256, uint256, uint80) {
        revert HistoricalRoundsUnsupported();
    }
}
