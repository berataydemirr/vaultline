#!/usr/bin/env bash
# Usage: ./script/deploy.sh local|fuji
#   local: needs anvil running and contracts/.env.local with PRIVATE_KEY (anvil account #0)
#   fuji : reads PRIVATE_KEY and FUJI_RPC_URL from the repo-root .env, verifies on Snowtrace
set -euo pipefail
cd "$(dirname "$0")/.."
NET="${1:-local}"
if [ "$NET" = "fuji" ]; then
  set -a; source ../.env; set +a
  # Snowtrace verification sometimes returns 502s; the deploy itself still lands. Sync either way,
  # then re-run script/verify.sh if any contract shows as unverified.
  forge script script/Deploy.s.sol:Deploy --rpc-url fuji --broadcast --verify --slow || echo "!! forge exited non-zero (often only verification); check the log above"
else
  set -a; source .env.local; set +a
  forge script script/Deploy.s.sol:Deploy --rpc-url local --broadcast
fi
node ../scripts/sync-web.mjs
