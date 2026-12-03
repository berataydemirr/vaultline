#!/usr/bin/env bash
# Re-submits source verification to Snowtrace (Routescan) for every contract in the latest Fuji deploy.
# Usage: ./script/verify.sh
set -euo pipefail
cd "$(dirname "$0")/.."
set -a; source ../.env; set +a
URL='https://api.routescan.io/v2/network/testnet/evm/43113/etherscan'
node -e 'const r=require("./broadcast/Deploy.s.sol/43113/run-latest.json");for(const t of r.transactions.filter(t=>t.transactionType==="CREATE"))console.log(t.contractAddress,t.contractName)' |
while read -r ADDR NAME; do
  echo "== $NAME $ADDR"
  forge verify-contract "$ADDR" "src/$NAME.sol:$NAME" --chain 43113 --verifier-url "$URL" --etherscan-api-key verifyContract \
    --rpc-url "$FUJI_RPC_URL" --guess-constructor-args --watch 2>&1 | grep -E "Pass|Fail|already|Error" | head -2 || true
done
