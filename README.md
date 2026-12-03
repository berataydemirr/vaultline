# TODO: Project name (working name: Vaultline)

**TODO: One sentence that says what the project does and for whom. Draft: "Treasury teams borrow stablecoins against their tokenized fund shares on Avalanche without selling them."**

---

## 1. At a glance

| | |
|---|---|
| **Event** | DeFi Hackathon · 4Vision × Team1 Türkiye · 2–5 Dec 2026 · Arkhaus İstanbul |
| **Challenge / track** | TODO: confirm. Proposed: Real-World Assets, Lending & Yield |
| **Short description** | Holders of tokenized money-market fund shares cannot get cash without selling. Vaultline is a lending market on Avalanche where those shares are collateral for stablecoin loans, and the issuer's allowlist still applies to every holder, including liquidators. |
| **Repository** | https://github.com/berataydemirr/vaultline |
| **Live demo** | TODO: Vercel URL after the first deploy |
| **Demo video** | TODO: 2.5 minutes at most |
| **Pitch deck** | TODO: link or "N/A" |
| **Network** | Avalanche Fuji (43113) |
| **L1 bonus claimed** | No (an issuer L1 is a stretch goal, decided on 4 Dec; see docs/PLAN.md) |
| **Tech stack** | Solidity 0.8.28, Foundry, OpenZeppelin 5.1, Chainlink Data Feeds, Next.js 15, wagmi, viem, RainbowKit |
| **Team** | TODO: see [Team](#14-team) |
| **Status** | Contracts and tests done and run end to end on a local chain; Fuji deployment and live frontend pending |

## 2. Event partner technologies

**Partner(s) of this event:** Avalanche (main). DT Cloud and Boundless (supporters).

**Did you use the partner's products?** Yes: Avalanche C-Chain (Fuji), the Chainlink AVAX/USD feed on Fuji, and the Avalanche MCP server during development. DT Cloud and Boundless are not used.

**What Avalanche does in this product:** The lending pool, the permissioned fund share and the NAV oracle run on Avalanche C-Chain, where most tokenized fund assets in the Avalanche ecosystem are issued. WAVAX collateral is priced by the Chainlink AVAX/USD feed on Fuji (`0x5498BB86BC934c8D34FDA08E81D444153d0D06aD`).

**What you would lose on another EVM chain:** The contracts are standard EVM. What is specific to Avalanche is where the collateral lives (tokenized funds such as BUIDL and Securitize issuances are on C-Chain) and sub-two-second deterministic finality, which keeps the window between a NAV drop and a settled liquidation short.

| Partner | Product | What it does in your project | How central is it? |
|---|---|---|---|
| Avalanche | C-Chain (Fuji) | Hosts the pool, the fund share, the NAV oracle and the test stablecoin | Core |
| Avalanche | Chainlink AVAX/USD feed on Fuji | Prices WAVAX collateral | Supporting |
| Avalanche | Avalanche MCP server | Docs and chain lookups while building | Minor |

**Bonus tasks attempted:** None so far.

## 3. Onchain deployments

### 3.1 Contracts

| Network | Contract / purpose | Address | Explorer link | Verified source |
|---|---|---|---|---|
| Avalanche Fuji | LendingPool: ERC-4626 lender vault (vlUSDC), collateral, borrow, repay, liquidation | `0xE84AF4dC8C6a5C331Ca84645FF3369B441656575` | [Snowtrace](https://testnet.snowtrace.io/address/0xE84AF4dC8C6a5C331Ca84645FF3369B441656575) | [Yes](https://testnet.snowtrace.io/address/0xE84AF4dC8C6a5C331Ca84645FF3369B441656575/contract/43113/code) |
| Avalanche Fuji | RWAToken: tMMF: permissioned tokenized money-market fund share (test token, allowlist enforced on transfer) | `0x1fFa8DB009f5419F69cCdc584c21924Af3D938ff` | [Snowtrace](https://testnet.snowtrace.io/address/0x1fFa8DB009f5419F69cCdc584c21924Af3D938ff) | [Yes](https://testnet.snowtrace.io/address/0x1fFa8DB009f5419F69cCdc584c21924Af3D938ff/contract/43113/code) |
| Avalanche Fuji | NavOracle: Fund NAV feed, Chainlink-compatible (published by the deployer on testnet) | `0xd9D0e1ACF1ADe33CCFD771B89b7CE85d5583C429` | [Snowtrace](https://testnet.snowtrace.io/address/0xd9D0e1ACF1ADe33CCFD771B89b7CE85d5583C429) | [Yes](https://testnet.snowtrace.io/address/0xd9D0e1ACF1ADe33CCFD771B89b7CE85d5583C429/contract/43113/code) |
| Avalanche Fuji | TestUSDC: tUSDC: test stablecoin lent and borrowed in the pool, hourly faucet | `0xEdD00a1838e9B330aAf85A8849849d4188F07913` | [Snowtrace](https://testnet.snowtrace.io/address/0xEdD00a1838e9B330aAf85A8849849d4188F07913) | [Yes](https://testnet.snowtrace.io/address/0xEdD00a1838e9B330aAf85A8849849d4188F07913/contract/43113/code) |

Also used, not deployed by us: WAVAX `0xd00ae08403B9bbb9124bB305C09058E32C39A48c` and the Chainlink AVAX/USD feed `0x5498BB86BC934c8D34FDA08E81D444153d0D06aD` on Fuji.

### 3.2 Transactions the demo shows

| What happens | Network | Explorer link |
|---|---|---|
| Borrower is onboarded: allowlisted and receives 100,000 tMMF (testnet stand-in for issuer KYC) | Avalanche Fuji | [0x0d67cd98…](https://testnet.snowtrace.io/tx/0x0d67cd98dea59f519c0544fe065d0093a833e131b217c5880ef4342d9721b62a) |
| Borrower posts 10,000 tMMF as collateral | Avalanche Fuji | [0x567beb7b…](https://testnet.snowtrace.io/tx/0x567beb7b62fc2f92f9155d0b292aa63bc47e527e770d54a3de6271a53cb05ab7) |
| Borrower draws 8,491.5 tUSDC against the fund shares (health factor 1.06) | Avalanche Fuji | [0x9b08d5db…](https://testnet.snowtrace.io/tx/0x9b08d5dbc3fa87794c9e98bb23cccf09baa052119e91da304fbff531a04c68bb) |
| Fund NAV drops from $1.00 to $0.90, health factor falls to 0.95 | Avalanche Fuji | [0xe50ccc15…](https://testnet.snowtrace.io/tx/0xe50ccc15aed92079f6a81e70692cc4c16aad7679a165682a7a6d35249e69c47f) |
| Allowlisted liquidator repays part of the debt and seizes tMMF with a 3% bonus; health factor back to 0.98 | Avalanche Fuji | [0xc8266155…](https://testnet.snowtrace.io/tx/0xc8266155c7eb2132c72ab3945a790f4b441b2a61572603603d1fd7d1c3a51d27) |
| NAV restored to $1.00 | Avalanche Fuji | [0xfa400d1b…](https://testnet.snowtrace.io/tx/0xfa400d1b8ec1b7b5385858c1c4e95bdacf00bde11fd1f98780778838490df2c9) |

### 3.3 Own Avalanche L1

N/A: we run on C-Chain. An issuer L1 connected over ICTT is a stretch goal (docs/PLAN.md, layer C).

## 4. Built at the event

- **First commit of the project:** 2026-12-03 (Istanbul, UTC+3), after kickoff. TODO: exact time from `git log --reverse` once final.
- **Before kickoff:** On 1 Dec the team wrote a prep prototype of the same idea in a separate local folder. It was never pushed, is not in this repository, and no code was copied from it; the contracts and frontend here were written again after kickoff.
- **Open-source libraries / starter kits:** [OpenZeppelin Contracts 5.1](https://github.com/OpenZeppelin/openzeppelin-contracts), [Chainlink contracts](https://github.com/smartcontractkit/chainlink-brownie-contracts) (interfaces only), [forge-std](https://github.com/foundry-rs/forge-std) and `forge init`, `create-next-app`, [wagmi](https://wagmi.sh), [viem](https://viem.sh), [RainbowKit](https://rainbowkit.com).
- **How you used AI:** TODO: confirm. So far: Claude Code with the Avalanche MCP server for contracts, tests, deploy scripts, frontend and docs.

---

## 5. Problem

A fintech treasury or crypto fund holds part of its cash in a tokenized money-market fund on Avalanche to earn the T-bill yield. When it needs dollars for a week, today it has two options: redeem the shares through the issuer (a cut-off time, often T+1 settlement, and the yield is lost), or sell them on a thin secondary market. Mainstream lending markets list only a few large RWA tokens and do not enforce the issuer's transfer rules, so a smaller fund's shares cannot be borrowed against at all. Avalanche holds about $1.7B of tokenized real-world assets but about $426M of DeFi TVL (DefiLlama, late Nov 2026): the assets are on chain but not usable as collateral.

## 6. Solution

1. The issuer allowlists the holder (KYC). On testnet the holder self-onboards and receives demo fund shares.
2. The holder posts fund shares to the pool. The share token checks the allowlist on every transfer, so the pool itself must be allowlisted.
3. The holder borrows tUSDC up to 85% of the shares' value, priced by the fund's NAV oracle. Lenders who supplied tUSDC earn the interest.
4. If the NAV falls and the health factor drops below 1, an allowlisted liquidator repays up to half the debt and receives shares at a 3% discount. A wallet that is not on the allowlist cannot liquidate, because it cannot receive the shares.

**What makes it different:** The issuer's compliance rule travels with the collateral, including into liquidations, so a fund can open a credit line for its own shares without a governance listing.

**Business model:** A 10% reserve factor on borrower interest goes to the protocol (implemented in `LendingPool`). Later: a listing and integration fee paid by issuers who want a credit line for their fund.

## 7. Demo

TODO: screenshots once the frontend panels are done.

**How to try it:** TODO: after the Fuji deploy and Vercel link: connect a Fuji wallet, click Onboard, post tMMF, borrow, see the transaction on Snowtrace.

## 8. Architecture

```mermaid
flowchart LR
    User([Holder / lender / liquidator]) --> Frontend[Next.js frontend]
    Frontend --> Wallet[Core / MetaMask]
    Wallet --> Pool[(LendingPool<br/>ERC-4626 + borrowing)]
    Pool <--> Fund[RWAToken tMMF<br/>allowlist on every transfer]
    Pool <--> USDC[TestUSDC]
    Pool <--> WAVAX[WAVAX]
    Pool --> NAV[NavOracle<br/>fund NAV]
    Pool --> CL[Chainlink AVAX/USD]
    Frontend -. reads .-> Pool
```

**Components**

| Component | Responsibility | Tech |
|---|---|---|
| `LendingPool` | Lender vault (ERC-4626), collateral accounting, borrowing, interest, liquidation | Solidity, OpenZeppelin |
| `RWAToken` | Tokenized fund share; both sides of every transfer must be allowlisted; issuer mint/burn | Solidity, OpenZeppelin AccessControl |
| `NavOracle` | NAV per share published by the fund administrator; same interface as a Chainlink feed | Solidity, Chainlink AggregatorV3Interface |
| `TestUSDC` | 6-decimal test stablecoin with an hourly faucet | Solidity |
| Frontend | Wallet connection, live market data, actions | Next.js, wagmi, viem, RainbowKit |

**Key flows:** On `borrow`, the pool accrues interest into the borrow index, records the debt as scaled units, prices every collateral the user posted through its oracle (rejecting prices older than the configured age), checks debt ≤ Σ value × LTV, then transfers tUSDC. On `liquidate`, it checks the health factor (Σ value × liquidation threshold ÷ debt) is below 1, caps the repayment at the close factor and at the collateral available, takes the stablecoin from the liquidator and sends the collateral plus bonus.

**Design decisions:** (1) Debt is stored as scaled units against a borrow index (the Aave/Compound pattern), so interest needs no per-user updates. (2) Every price goes through `AggregatorV3Interface`, so the NAV oracle can be replaced by a Chainlink NAV feed without changing the pool. (3) Compliance lives in the token, not the pool, as with real security tokens.

### 8.1 Security and risks

| Risk | Applies? | How it is handled | Test |
|---|---|---|---|
| Reentrancy | Yes | `nonReentrant` on every external function that moves tokens; state is written before transfers | Covered by the flow tests in `LendingPool.t.sol` |
| Oracle manipulation / stale prices | Yes | Prices only from oracles (no DEX spot price); per-collateral max price age; non-positive answers rejected | `test_Borrow_RevertsOnStalePrice` |
| Liquidation / insolvency / bad debt | Yes | Health factor, 50% close factor, liquidation threshold × (1 + bonus) < 100% enforced at listing; if collateral runs out, all of it is seized and the remaining debt stays recorded | `test_Liquidate_AfterNavDrop`, `test_Liquidate_SeizesAllWhenCollateralShort`, `test_RiskConfig_RejectsUnsafeParameters` |
| Access control (admin, upgrade, pause) | Yes | Roles (`RISK_ROLE`, `PAUSER_ROLE`, admin); no upgradeability; pause blocks deposits, borrows and liquidations but never repayments or withdrawals | `test_RiskConfig_OnlyRiskRole`, `test_WithdrawReserves_OnlyAdmin`, `test_Repay_WorksWhilePaused` |
| Decimals and rounding | Yes | All USD math in 18 decimals with `Math.mulDiv`; debt rounds up, repayment burn rounds down (in favour of the pool) | `testFuzz_RepayNeverLeavesDustAfterFullRepay` |
| Front-running / MEV | Partly | Liquidations are open to any allowlisted address, so racing is possible but only among KYC'd parties; NAV updates are pushed by the administrator | N/A: no ordering-dependent pricing to test |
| First-depositor / share inflation (vaults) | Yes | ERC-4626 virtual offset of 12 decimals | `test_FirstDepositorDonationAttack_IsUnprofitable` |

**Static analysis:** Not run yet.

## 9. Tech stack

| Layer | Technology | Why this choice |
|---|---|---|
| Contracts | Solidity 0.8.28, Foundry, OpenZeppelin 5.1 | Fast test loop with fuzzing; audited ERC-20, ERC-4626 and access control |
| Frontend | Next.js 15, wagmi 2, viem 2, RainbowKit 2 | Standard typed EVM stack; Core wallet supported |
| Backend / indexing | N/A | The frontend reads the pool directly; `getBorrowers()` replaces an indexer at this size |
| Oracles / data | Chainlink AVAX/USD (Fuji); `NavOracle` for fund NAV | Real feed where one exists on Fuji; NAV has no public Fuji feed |
| AI / ML | N/A | The product has no AI component |
| Blockchain | Avalanche Fuji C-Chain | Where tokenized funds on Avalanche live; fast finality |

## 10. AI and agents

N/A: the product has no AI component. AI use during development is listed in section 4.

## 11. Getting started

**Prerequisites:** Node.js 20+, Foundry, Git Bash on Windows, and a wallet with Fuji test AVAX from https://build.avax.network/console/primary-network/faucet. Full walkthrough: [docs/SETUP.md](docs/SETUP.md).

```bash
git clone https://github.com/berataydemirr/vaultline.git
cd vaultline
cp .env.example .env          # then add your own Fuji-only keys
cd contracts && ./script/setup.sh && forge test && cd ..
cd web && npm install && npm run dev
```

**Environment variables:** variable names and what they are for. Values stay in your own `.env`, which is never committed.

| Variable | Required | What it is for |
|---|---|---|
| `FUJI_RPC_URL` | Yes | Fuji RPC endpoint |
| `PRIVATE_KEY` | Only to deploy | Fuji-only deployer key (admin, NAV publisher, demo liquidator) |
| `BORROWER_KEY` | Only for the CLI demo | Fuji-only key used as the demo borrower |
| `NEXT_PUBLIC_FUJI_RPC_URL` | No | RPC the frontend reads from (`web/.env.local`) |
| `NEXT_PUBLIC_WC_PROJECT_ID` | No | WalletConnect id for mobile wallets |
| `NEXT_PUBLIC_ENABLE_LOCAL` | No | Shows the local anvil chain in development |

**Tests:** `cd contracts && forge test` runs 49 tests, including fuzz tests: every function that moves funds (deposit, withdraw, redeem, post and withdraw collateral, borrow, repay, liquidate, withdraw reserves, faucet, onboarding, transfers) with its failure paths.

## 12. Project structure

```text
.
├── contracts/          Foundry project
│   ├── src/            LendingPool, RWAToken, NavOracle, TestUSDC
│   ├── test/           unit, failure-path and fuzz tests
│   └── script/         Deploy.s.sol, deploy.sh, demo-flow.sh, setup.sh
├── web/                Next.js frontend (src/generated is written by scripts/sync-web.mjs)
├── scripts/            check-submission.mjs (template), sync-web.mjs
├── docs/               PLAN.md, SETUP.md, template guides
└── hackathon.json      facts for the jury and the judge tool
```

## 13. What works, what does not

| Feature | Status | Notes |
|---|---|---|
| Lender vault, borrowing, interest, liquidation | 🟡 Partial | Done and tested; runs end to end on a local chain; not yet on Fuji |
| Allowlist enforcement incl. liquidators | 🟡 Partial | Done and tested; not yet on Fuji |
| WAVAX collateral with Chainlink price | 🟡 Partial | Wired to the live Fuji feed in the deploy script; not yet deployed |
| Frontend | 🟡 Partial | Wallet connection and live market view; action panels in progress |
| tUSDC stablecoin | 🧪 Mocked | Test token with a faucet; on mainnet this would be USDC |
| tMMF fund share and its NAV | 🧪 Mocked | A real fund cannot be issued at a hackathon; the NAV is published by the deployer instead of a fund administrator or Chainlink NAV feed |

**Known limitations:** The borrowed stablecoin is valued at exactly $1. Bad debt is recorded but not socialised. The NAV oracle has a single publisher.

**Next steps:** TODO: confirm. Proposed: a pilot with one fund issuer on Fuji, an issuer L1 with ICTT bridging, a Chainlink NAV feed, and a Team1 grant application.

## 14. Team

| Name | Role in this project | GitHub | Contact (X / LinkedIn) |
|---|---|---|---|
| TODO | TODO | TODO | TODO |

**After the hackathon:** TODO

## 15. Anything else

TODO: answers to the judges' questions (HACKATHON.md, Procedure step 6), or delete this section.

## 16. License

MIT, see [LICENSE](LICENSE).

---

<sub>Built at the DeFi Hackathon by 4Vision × Team1 Türkiye. Started from the DeFi Hackathon template, based on the <a href="https://github.com/Team1-Turkiye/hackathon-template">Team1 Türkiye hackathon template</a>.</sub>
