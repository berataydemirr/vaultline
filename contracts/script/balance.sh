#!/usr/bin/env bash
# Fuji AVAX balance of the deployer and demo-borrower keys in the repo-root .env.
set -euo pipefail
cd "$(dirname "$0")/.."
set -a; source ../.env; set +a
for k in PRIVATE_KEY BORROWER_KEY; do
  a=$(cast wallet address --private-key "${!k}")
  echo "$k $a $(cast balance --rpc-url "$FUJI_RPC_URL" --ether "$a") AVAX"
done
