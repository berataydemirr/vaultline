#!/usr/bin/env bash
# The demo scenario from the command line, printing each transaction hash:
# onboard -> post tMMF -> borrow max -> NAV shock -> liquidate -> NAV back to $1.
# Usage: ./script/demo-flow.sh local|fuji   (fuji reads the repo-root .env)
set -euo pipefail
cd "$(dirname "$0")/.."
NET="${1:-local}"
if [ "$NET" = "fuji" ]; then set -a; source ../.env; set +a; RPC="$FUJI_RPC_URL"; CHAIN=43113
else set -a; source .env.local; set +a; RPC=http://127.0.0.1:8545; CHAIN=31337; fi

D="deployments/$CHAIN.json"
addr() { grep -o "\"$1\": *\"0x[0-9a-fA-F]*\"" "$D" | grep -o '0x[0-9a-fA-F]*'; }
POOL=$(addr pool); FUND=$(addr fund); USDC=$(addr usdc); NAV=$(addr navOracle)
BORROWER=$(cast wallet address --private-key "$BORROWER_KEY")
send() { local key=$1 label=$2; shift 2
  local h; h=$(cast send --rpc-url "$RPC" --private-key "$key" --json "$@" | grep -o '"transactionHash":"0x[0-9a-f]*"' | head -1 | grep -o '0x[0-9a-f]*')
  echo "  $label: $h"; }
hf() { cast call --rpc-url "$RPC" "$POOL" "healthFactor(address)(uint256)" "$BORROWER" | awk '{print $1}'; }

echo "pool $POOL  borrower $BORROWER"
if [ "$NET" = "fuji" ] && [ "$(cast balance --rpc-url "$RPC" "$BORROWER")" = "0" ]; then
  send "$PRIVATE_KEY" "gas for borrower" "$BORROWER" --value 0.05ether
fi
send "$PRIVATE_KEY" "NAV \$1.00" "$NAV" "publish(int256)" 100000000
if [ "$(cast call --rpc-url "$RPC" "$FUND" "hasOnboarded(address)(bool)" "$BORROWER")" = "false" ]; then
  send "$BORROWER_KEY" "onboard (KYC + 100k tMMF)" "$FUND" "demoOnboard()"
fi
send "$BORROWER_KEY" "approve tMMF" "$FUND" "approve(address,uint256)" "$POOL" "$(cast max-uint)"
send "$BORROWER_KEY" "post 10,000 tMMF" "$POOL" "depositCollateral(address,uint256)" "$FUND" 10000000000000000000000
MAX=$(cast call --rpc-url "$RPC" "$POOL" "availableToBorrow(address)(uint256)" "$BORROWER" | awk '{print $1}')
send "$BORROWER_KEY" "borrow $((MAX * 999 / 1000)) (6 dp)" "$POOL" "borrow(uint256)" "$((MAX * 999 / 1000))"
echo "  health factor $(hf)"
send "$PRIVATE_KEY" "NAV shock \$0.90" "$NAV" "publish(int256)" 90000000
echo "  health factor $(hf)"
send "$PRIVATE_KEY" "approve tUSDC" "$USDC" "approve(address,uint256)" "$POOL" "$(cast max-uint)"
send "$PRIVATE_KEY" "liquidate" "$POOL" "liquidate(address,address,uint256)" "$BORROWER" "$FUND" "$(cast max-uint)"
echo "  health factor $(hf)"
send "$PRIVATE_KEY" "NAV \$1.00" "$NAV" "publish(int256)" 100000000
