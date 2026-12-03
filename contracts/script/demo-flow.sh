#!/usr/bin/env bash
# The demo scenario from the command line, printing each transaction hash:
# Ayse onboards -> posts 100 g of digital gold -> draws TL -> gold drops 15% -> the bank's desk
# liquidates part of the loan -> gold price restored.
# Usage: ./script/demo-flow.sh local|fuji   (fuji reads the repo-root .env)
set -euo pipefail
cd "$(dirname "$0")/.."
NET="${1:-local}"
if [ "$NET" = "fuji" ]; then set -a; source ../.env; set +a; RPC="$FUJI_RPC_URL"; CHAIN=43113
else set -a; source .env.local; set +a; RPC=http://127.0.0.1:8545; CHAIN=31337; fi

D="deployments/$CHAIN.json"
addr() { grep -o "\"$1\": *\"0x[0-9a-fA-F]*\"" "$D" | grep -o '0x[0-9a-fA-F]*'; }
POOL=$(addr pool); GOLD=$(addr gold); TL=$(addr tl); GORACLE=$(addr goldOracle)
BORROWER=$(cast wallet address --private-key "$BORROWER_KEY")
send() { local key=$1 label=$2; shift 2
  local h; h=$(cast send --rpc-url "$RPC" --private-key "$key" --json "$@" | grep -o '"transactionHash":"0x[0-9a-f]*"' | head -1 | grep -o '0x[0-9a-f]*')
  echo "  $label: $h"; }
hf() { cast call --rpc-url "$RPC" "$POOL" "healthFactor(address)(uint256)" "$BORROWER" | awk '{print $1}'; }

echo "pool $POOL  borrower $BORROWER"
if [ "$NET" = "fuji" ] && [ "$(cast balance --rpc-url "$RPC" "$BORROWER")" = "0" ]; then
  send "$PRIVATE_KEY" "gas for borrower" "$BORROWER" --value 0.05ether
fi
send "$PRIVATE_KEY" "gold 6,000 TRY/g" "$GORACLE" "publish(int256)" 600000000000
if [ "$(cast call --rpc-url "$RPC" "$GOLD" "hasOnboarded(address)(bool)" "$BORROWER")" = "false" ]; then
  send "$BORROWER_KEY" "onboard (KYC + 100 g tGOLD)" "$GOLD" "demoOnboard()"
fi
send "$BORROWER_KEY" "approve tGOLD" "$GOLD" "approve(address,uint256)" "$POOL" "$(cast max-uint)"
send "$BORROWER_KEY" "post 100 g gold" "$POOL" "depositCollateral(address,uint256)" "$GOLD" 100000000000000000000
MAX=$(cast call --rpc-url "$RPC" "$POOL" "availableToBorrow(address)(uint256)" "$BORROWER" | awk '{print $1}')
AMT=$((MAX * 97 / 100))
send "$BORROWER_KEY" "borrow $((AMT / 1000000)) TRY" "$POOL" "borrow(uint256)" "$AMT"
echo "  health factor $(hf)"
send "$PRIVATE_KEY" "gold drops to 5,100 TRY/g" "$GORACLE" "publish(int256)" 510000000000
echo "  health factor $(hf)"
send "$PRIVATE_KEY" "approve tTRY" "$TL" "approve(address,uint256)" "$POOL" "$(cast max-uint)"
send "$PRIVATE_KEY" "liquidate" "$POOL" "liquidate(address,address,uint256)" "$BORROWER" "$GOLD" "$(cast max-uint)"
echo "  health factor $(hf)"
send "$PRIVATE_KEY" "gold back to 6,000 TRY/g" "$GORACLE" "publish(int256)" 600000000000
