#!/usr/bin/env bash
# Republishes the current value of every mock price feed so the pool's 3-day staleness check passes.
# Run it on the morning of judging (and any time the site shows StalePrice).
# Usage: ./script/refresh-prices.sh local|fuji   (fuji reads the repo-root .env)
set -euo pipefail
cd "$(dirname "$0")/.."
NET="${1:-local}"
if [ "$NET" = "fuji" ]; then set -a; source ../.env; set +a; RPC="$FUJI_RPC_URL"; CHAIN=43113
else set -a; source .env.local; set +a; RPC=http://127.0.0.1:8545; CHAIN=31337; fi

D="deployments/$CHAIN.json"
addr() { grep -o "\"$1\": *\"0x[0-9a-fA-F]*\"" "$D" | grep -o '0x[0-9a-fA-F]*'; }
for key in goldOracle navOracle usdTryOracle; do
  O=$(addr "$key")
  V=$(cast call --rpc-url "$RPC" "$O" "latestRoundData()(uint80,int256,uint256,uint256,uint80)" | sed -n 2p | awk '{print $1}')
  H=$(cast send --rpc-url "$RPC" --private-key "$PRIVATE_KEY" --json "$O" "publish(int256)" "$V" | grep -o '"transactionHash":"0x[0-9a-f]*"' | head -1 | grep -o '0x[0-9a-f]*')
  echo "  $key republished $V: $H"
done
