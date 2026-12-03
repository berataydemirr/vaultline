#!/usr/bin/env bash
# Installs pinned Foundry dependencies into lib/ (run once after cloning).
set -euo pipefail
cd "$(dirname "$0")/.."
forge install --no-git \
  foundry-rs/forge-std@v1.17.0 \
  OpenZeppelin/openzeppelin-contracts@v5.1.0 \
  smartcontractkit/chainlink-brownie-contracts@1.3.0
