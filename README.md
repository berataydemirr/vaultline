# Vaultline

**A bank-run TL credit line on Avalanche: households pledge digital gold, money-market fund shares or AVAX and draw Turkish lira without selling their savings.**

---

## 1. At a glance

| | |
|---|---|
| **Event** | DeFi Hackathon · 4Vision × Team1 Türkiye · 2–5 Dec 2026 · Arkhaus İstanbul |
| **Challenge / track** | Real-World Assets (main), Lending & Yield |
| **Short description** | Turkish households keep their savings in gold and money-market funds, but when cash runs short they roll credit-card debt or sell the gold. Vaultline lets a bank lend TL against those savings on Avalanche: the gold and fund shares are permissioned tokens, the gold supply is capped by an on-chain reserve attestation, and the TL stays a bank deposit token, so no crypto is used for payment. |
| **Repository** | https://github.com/berataydemirr/vaultline |
| **Live demo** | https://vaultline-beryl.vercel.app |
| **Demo video** | TODO: 2.5 minutes at most |
| **Pitch deck** | TODO: link or "N/A" |
| **Network** | Avalanche Fuji (43113) |
| **L1 bonus claimed** | No (a bank-run permissioned L1 is the next layer, decided on 4 Dec; see [docs/PLAN.md](docs/PLAN.md)) |
| **Tech stack** | Solidity 0.8.28, Foundry, OpenZeppelin 5.1, Chainlink Data Feeds, Next.js 15, wagmi, viem, RainbowKit |
| **Team** | TODO: see [Team](#14-team) |
| **Status** | Contracts deployed and verified on Fuji, demo flow recorded on chain, live frontend with customer, treasury, risk-desk and reserves views |

## 2. Event partner technologies

**Partner(s) of this event:** Avalanche (main). DT Cloud and Boundless (supporters).

**Did you use the partner's products?** Yes: Avalanche C-Chain (Fuji), the Chainlink AVAX/USD feed on Fuji, and the Avalanche MCP server during development. DT Cloud and Boundless are not used.

**What Avalanche does in this product:** The credit pool, the permissioned gold and fund tokens, the price feeds and the TL deposit token all run on Avalanche C-Chain. AVAX collateral is priced by the live Chainlink AVAX/USD feed on Fuji (`0x5498BB86BC934c8D34FDA08E81D444153d0D06aD`), multiplied by a USD/TRY feed in `ComposedOracle`. The frontend measures and shows the time from broadcast to receipt for every transaction.

**What you would lose on another EVM chain:** The contracts are standard EVM. What Avalanche adds is the path to production: a bank can run its own permissioned L1 (validator set it controls, `txAllowList` so only KYC'd addresses transact, its own gas token) and still reach C-Chain liquidity over ICM/ICTT. Sub-second deterministic finality matters for a credit product: a loan pays out and a liquidation settles in one block, with no reorg risk between a price drop and the sale of collateral.

| Partner | Product | What it does in your project | How central is it? |
|---|---|---|---|
| Avalanche | C-Chain (Fuji) | Hosts the pool, gold token, fund token, TL token and price feeds | Core |
| Avalanche | Chainlink AVAX/USD feed on Fuji | Prices AVAX collateral (via `ComposedOracle`) | Supporting |
| Avalanche | Avalanche MCP server | Docs and chain lookups while building | Minor |

**Bonus tasks attempted:** None so far.

## 3. Onchain deployments

### 3.1 Contracts

| Network | Contract / purpose | Address | Explorer link | Verified source |
|---|---|---|---|---|
| Avalanche Fuji | LendingPool: TL credit pool, ERC-4626 treasury vault (vlTRY), collateral, borrow, repay, liquidation | `0x8f6337a9123548aBDF398523BEAC0F276EC8920e` | [Snowtrace](https://testnet.snowtrace.io/address/0x8f6337a9123548aBDF398523BEAC0F276EC8920e) | [Yes](https://testnet.snowtrace.io/address/0x8f6337a9123548aBDF398523BEAC0F276EC8920e/contract/43113/code) |
| Avalanche Fuji | TestTRY: tTRY, test tokenized TL bank deposit, hourly faucet | `0x5cda66E4B8ec27916dC36E4f11f0b9bbB9De8064` | [Snowtrace](https://testnet.snowtrace.io/address/0x5cda66E4B8ec27916dC36E4f11f0b9bbB9De8064) | [Yes](https://testnet.snowtrace.io/address/0x5cda66E4B8ec27916dC36E4f11f0b9bbB9De8064/contract/43113/code) |
| Avalanche Fuji | GoldToken: tGOLD, permissioned digital gold (1 token = 1 g), mints capped by the custodian's reserve attestation | `0x5e8fe4eB5e71a483f42ceB0991744D9F51Dd219B` | [Snowtrace](https://testnet.snowtrace.io/address/0x5e8fe4eB5e71a483f42ceB0991744D9F51Dd219B) | [Yes](https://testnet.snowtrace.io/address/0x5e8fe4eB5e71a483f42ceB0991744D9F51Dd219B/contract/43113/code) |
| Avalanche Fuji | RWAToken: tPPF, permissioned money-market fund share | `0xE72876415FCFf2b2A1D7c2AA237DB267d3E5A5B4` | [Snowtrace](https://testnet.snowtrace.io/address/0xE72876415FCFf2b2A1D7c2AA237DB267d3E5A5B4) | [Yes](https://testnet.snowtrace.io/address/0xE72876415FCFf2b2A1D7c2AA237DB267d3E5A5B4/contract/43113/code) |
| Avalanche Fuji | NavOracle: gold price, TL per gram | `0x1da4329b97c399809692AEEED84b6cc6b3601834` | [Snowtrace](https://testnet.snowtrace.io/address/0x1da4329b97c399809692AEEED84b6cc6b3601834) | [Yes](https://testnet.snowtrace.io/address/0x1da4329b97c399809692AEEED84b6cc6b3601834/contract/43113/code) |
| Avalanche Fuji | NavOracle: fund NAV in TL | `0x49E121746b481A3Aa35e127F68c5A426250Bfc3e` | [Snowtrace](https://testnet.snowtrace.io/address/0x49E121746b481A3Aa35e127F68c5A426250Bfc3e) | [Yes](https://testnet.snowtrace.io/address/0x49E121746b481A3Aa35e127F68c5A426250Bfc3e/contract/43113/code) |
| Avalanche Fuji | NavOracle: USD/TRY | `0xD2e5101E6c6d0B465dd3aff81486bec002A47375` | [Snowtrace](https://testnet.snowtrace.io/address/0xD2e5101E6c6d0B465dd3aff81486bec002A47375) | [Yes](https://testnet.snowtrace.io/address/0xD2e5101E6c6d0B465dd3aff81486bec002A47375/contract/43113/code) |
| Avalanche Fuji | ComposedOracle: AVAX/TRY = Chainlink AVAX/USD × USD/TRY | `0x3341FEC725AcF74FF4269299d49bBefa5fcD3199` | [Snowtrace](https://testnet.snowtrace.io/address/0x3341FEC725AcF74FF4269299d49bBefa5fcD3199) | [Yes](https://testnet.snowtrace.io/address/0x3341FEC725AcF74FF4269299d49bBefa5fcD3199/contract/43113/code) |

Also used, not deployed by us: WAVAX `0xd00ae08403B9bbb9124bB305C09058E32C39A48c` and the Chainlink AVAX/USD feed `0x5498BB86BC934c8D34FDA08E81D444153d0D06aD` on Fuji.

### 3.2 Transactions the demo shows

Ayşe pledges 100 g of gold, draws TL, gold falls 15%, the bank's desk liquidates part of the loan.

| What happens | Network | Explorer link |
|---|---|---|
| Risk desk publishes the gold price: 6,000 TL per gram | Avalanche Fuji | [0x32b8f169…](https://testnet.snowtrace.io/tx/0x32b8f169db1af6154806384142808ac69849be2bfd15434760c253eb10d10d35) |
| Customer is onboarded: KYC-allowlisted and receives 100 g of digital gold (testnet stand-in for the bank's KYC) | Avalanche Fuji | [0xe94b5580…](https://testnet.snowtrace.io/tx/0xe94b55801686e3cf8510b44100c5699ab94fd2f83558b5434ee84558e501b1ae) |
| Customer pledges 100 g of gold as collateral | Avalanche Fuji | [0x7084d9b4…](https://testnet.snowtrace.io/tx/0x7084d9b4bb75f52f3e07ec9a950123ce2ca6ca5606972a129c165df815bd01c6) |
| Customer draws 436,500 TL against the gold (health factor 1.168) | Avalanche Fuji | [0x7b9e0916…](https://testnet.snowtrace.io/tx/0x7b9e09164f93c6e26c2b5f928d7345597eb96998ee8defb087bc7493b8f10664) |
| Gold falls 15% to 5,100 TL per gram; health factor drops to 0.993 | Avalanche Fuji | [0x153647be…](https://testnet.snowtrace.io/tx/0x153647bea8c29945cf885008e849ef73c21fa54185a22ee120606eb9ac9b513b) |
| Bank's allowlisted desk repays half the loan and takes gold at a 5% bonus; health factor back to 1.094 | Avalanche Fuji | [0x31b54069…](https://testnet.snowtrace.io/tx/0x31b5406971af315a69a73e34d4892fe8b223911e3b6d0368f0fbd5a891993e37) |
| Gold price restored to 6,000 TL per gram | Avalanche Fuji | [0xa103c747…](https://testnet.snowtrace.io/tx/0xa103c747d698c7200e5a25988b942a2de6faf00321fa2e8b09ad925e21905248) |

### 3.3 Own Avalanche L1

N/A: we run on C-Chain. A bank-run permissioned L1 connected over ICTT is the next layer ([docs/PLAN.md](docs/PLAN.md), layer C).

## 4. Built at the event

- **First commit of the project:** 2026-12-03 12:17 (Istanbul, UTC+3), after kickoff. The earlier commits in the history are the organisers' template.
- **Before kickoff:** On 1 Dec the team wrote a prep prototype of an earlier idea (stablecoin loans against tokenized fund shares) in a separate local folder. It was never pushed, is not in this repository, and no code was copied from it; everything here was written after kickoff. On 3 Dec the product changed to TL credit against household gold and fund shares.
- **Open-source libraries / starter kits:** [OpenZeppelin Contracts 5.1](https://github.com/OpenZeppelin/openzeppelin-contracts), [Chainlink contracts](https://github.com/smartcontractkit/chainlink-brownie-contracts) (interfaces only), [forge-std](https://github.com/foundry-rs/forge-std) and `forge init`, `create-next-app`, [wagmi](https://wagmi.sh), [viem](https://viem.sh), [RainbowKit](https://rainbowkit.com).
- **How you used AI:** TODO: confirm. So far: Claude Code with the Avalanche MCP server for contracts, tests, deploy scripts, frontend, docs and market research.

---

## 5. Problem

Ayşe has 100 g of gold from her wedding and some money in a money-market fund. At the end of the month she is short of cash. Today she has two options: roll the balance on her credit card, or sell the gold and lose it for good.

- Many households hit the first option's wall. According to the Banks Association of Turkey (TBB), 190,399 people entered legal follow-up over credit-card debt in September 2026 alone.
- Lending against savings exists in Turkish rules but barely in retail products. BDDK regulation counts gold deposit accounts and fund shares as acceptable loan collateral, yet retail gold-backed loans are niche (for example a TEB product for women entrepreneurs of up to 30,000 TL). BES-backed loans, launched in 2024, show the regulator accepts borrowing against savings.
- The rails now exist. Takasbank's blockchain gold transfer system BiGA has run since 2019 with gold held at the Turkish Mint and banks such as Ziraat, VakıfBank, Garanti BBVA and Kuveyt Türk connected. Treasury communiqué 2026/1 (29 July 2026) set a framework for digital precious metals.
- Elsewhere this is a mass-market product: India's gold loan market is about ₹19 lakh crore (March 2026).

## 6. Solution

1. **Onboard.** The bank KYCs Ayşe and allowlists her wallet. Her gold (tGOLD, 1 token = 1 g) and fund shares (tPPF) are permissioned tokens. On testnet one click onboards and gives sample savings.
2. **Pledge.** She posts gold, fund shares or AVAX to the pool. The tokens check the allowlist on every transfer, so the pool itself is allowlisted.
3. **Draw TL.** She borrows up to the collateral's loan-to-value (gold 75%, fund 85%, AVAX 50%). TL arrives as a tokenized bank deposit (tTRY) in about a second. The rate follows utilization (30% base, 42% at the 80% kink).
4. **Repay or top up.** She repays any time; interest accrues per second. The app shows her health factor, how far prices can fall, and a what-if slider for the gold price.
5. **If gold falls.** Below health factor 1 the bank's desk (an allowlisted liquidator) repays up to half the loan and receives that value in gold plus a 5% bonus. The rest of her gold stays hers. A wallet that is not on the allowlist cannot liquidate, because it cannot receive the gold.
6. **Proof of reserve.** The custodian attests the grams it holds on chain; the gold token refuses any mint that would push supply above that number, and anyone can read the backing ratio.

**What makes it different:** Credit against savings people already own, run by the bank on its own books (TL never leaves the banking system, so no conflict with Turkey's 2021 ban on paying with crypto), with compliance and reserve backing enforced by the tokens themselves.

**Business model:** The bank earns the loan interest. A 10% reserve factor on interest accrues to the operator (implemented in `LendingPool`, `withdrawReserves`). Vaultline would be licensed to banks as software, priced on credit volume.

## 7. Demo

**How to try it:** Open https://vaultline-beryl.vercel.app with a wallet on Avalanche Fuji (test AVAX from the [Fuji faucet](https://build.avax.network/console/primary-network/faucet)).

1. **Customer** tab: click *KYC + get 100 g gold*, then pledge it, then *Max* and *Draw*. Every transaction shows its time to finality and a Snowtrace link.
2. Move the *What if gold moves?* slider to see when the loan would be liquidated.
3. **Risk desk** tab: live price feeds (including Chainlink AVAX/USD) and the loan book, riskiest first, with a *Liquidate* button for any loan below 1.00. Only the bank's publisher can move prices, so visitors cannot crash them; the recorded liquidation is in section 3.2.
4. **Reserves** tab: the gold reserve, supply and backing ratio, read from the token.
5. **Treasury** tab: supply or withdraw TL as the bank's treasury and watch the vlTRY shares grow.

Command-line replay of the whole scenario: `cd contracts && ./script/demo-flow.sh fuji`.

## 8. Architecture

```mermaid
flowchart LR
    User([Customer / treasury / risk desk]) --> Frontend[Next.js frontend]
    Frontend --> Wallet[Core / MetaMask / WalletConnect]
    Wallet --> Pool[(LendingPool<br/>vlTRY ERC-4626 + credit)]
    Pool <--> TL[TestTRY<br/>tokenized TL deposit]
    Pool <--> Gold[GoldToken<br/>allowlist + proof of reserve]
    Pool <--> Fund[RWAToken tPPF<br/>allowlist]
    Pool <--> WAVAX[WAVAX]
    Pool --> GO[NavOracle gold TL/g]
    Pool --> NO[NavOracle fund NAV]
    Pool --> CO[ComposedOracle AVAX/TRY]
    CO --> CL[Chainlink AVAX/USD]
    CO --> UT[NavOracle USD/TRY]
    Frontend -. reads .-> Pool
```

**Components**

| Component | Responsibility | Tech |
|---|---|---|
| `LendingPool` | Treasury vault (ERC-4626), collateral accounting, borrowing, interest, liquidation. Currency-agnostic: all values in WAD units of the quote currency (TL) | Solidity, OpenZeppelin |
| `GoldToken` | Digital gold; extends `RWAToken`; `CUSTODIAN_ROLE` attests `reserveGrams`; every mint path reverts with `ExceedsReserve` above it; `backingRatio()` and `isFullyBacked()` are public | Solidity, OpenZeppelin AccessControl |
| `RWAToken` | Permissioned token; both sides of every transfer must be allowlisted; issuer mint/burn; testnet `demoOnboard` | Solidity, OpenZeppelin AccessControl |
| `NavOracle` | Price published by its owner (gold, NAV, USD/TRY); Chainlink `AggregatorV3Interface` | Solidity |
| `ComposedOracle` | Multiplies two feeds; reports the older of the two timestamps so staleness of either input blocks borrowing | Solidity |
| `TestTRY` | 6-decimal test TL deposit token, hourly faucet | Solidity |
| Frontend | Customer, treasury, risk-desk and reserves views; simulates every call first and shows the decoded revert reason | Next.js, wagmi, viem, RainbowKit |

**Key flows:** On `borrow`, the pool accrues interest into the borrow index, records the debt as scaled units, prices every posted collateral through its oracle (rejecting prices older than 3 days), checks debt ≤ Σ value × LTV, then transfers tTRY. On `liquidate`, it checks the health factor (Σ value × liquidation threshold ÷ debt) is below 1, caps the repayment at the 50% close factor and at the collateral available, takes tTRY from the liquidator and sends collateral worth the repayment plus the asset's bonus.

**Design decisions:** (1) Debt is stored as scaled units against a borrow index (the Aave/Compound pattern). (2) Every price goes through `AggregatorV3Interface`, so a mock publisher can be swapped for a Chainlink feed by configuration (`setOracle`). (3) Compliance and reserve backing live in the tokens, not the pool, as with real security tokens. (4) The pool does not know the currency: the same contract lends USD stablecoins or TL.

### 8.1 Security and risks

| Risk | Applies? | How it is handled | Test |
|---|---|---|---|
| Reentrancy | Yes | `nonReentrant` on every external function that moves tokens; state is written before transfers | Covered by the flow tests in `LendingPool.t.sol` |
| Oracle manipulation / stale prices | Yes | Prices only from oracles (no DEX spot price); 3-day max price age per collateral; non-positive answers rejected; composed feed takes the older timestamp | `test_Borrow_RevertsOnStalePrice`, `test_UsesOlderTimestamp`, `test_RevertsOnBadInput` |
| Liquidation / insolvency / bad debt | Yes | Health factor, 50% close factor, liquidation threshold × (1 + bonus) < 100% enforced at listing; if collateral runs out, all of it is seized and the remaining debt stays recorded | `test_BorrowAgainstGold_ThenLiquidateOnDrop`, `test_Liquidate_SeizesAllWhenCollateralShort`, `test_RiskConfig_RejectsUnsafeParameters` |
| Unbacked collateral | Yes | Gold mints capped by the attested reserve; a shortfall is visible on chain and blocks new mints | `test_Mint_UpToReserve`, `test_ReserveShortfall_IsVisibleAndBlocksMints`, `test_DemoOnboard_RespectsReserve` |
| Access control (admin, upgrade, pause) | Yes | Roles (`RISK_ROLE`, `PAUSER_ROLE`, admin, `CUSTODIAN_ROLE`, `COMPLIANCE_ROLE`); no upgradeability; pause blocks deposits, borrows and liquidations but never repayments or withdrawals | `test_RiskConfig_OnlyRiskRole`, `test_Attest_OnlyCustodian`, `test_Repay_WorksWhilePaused` |
| Unauthorised liquidators | Yes | Liquidators must be allowlisted on the token they receive | `test_Liquidation_RequiresAllowlistedLiquidator`, `test_Liquidate_RevertsForNonAllowlistedLiquidator` |
| Decimals and rounding | Yes | All value math in 18 decimals with `Math.mulDiv`; debt rounds up, repayment burn rounds down (in favour of the pool); mixed-decimal feeds normalised | `testFuzz_RepayNeverLeavesDustAfterFullRepay`, `test_MixedDecimals` |
| Front-running / MEV | Partly | Liquidations are open only to allowlisted addresses, so racing is possible only among KYC'd parties; prices are pushed by the publisher | N/A: no ordering-dependent pricing to test |
| First-depositor / share inflation (vaults) | Yes | ERC-4626 virtual offset of 12 decimals | `test_FirstDepositorDonationAttack_IsUnprofitable` |

**Static analysis:** Not run yet.

## 9. Tech stack

| Layer | Technology | Why this choice |
|---|---|---|
| Contracts | Solidity 0.8.28, Foundry, OpenZeppelin 5.1 | Fast test loop with fuzzing; audited ERC-20, ERC-4626 and access control |
| Frontend | Next.js 15, wagmi 2, viem 2, RainbowKit 2, Tailwind 4 | Standard typed EVM stack; Core wallet supported |
| Backend / indexing | N/A | The frontend reads the pool directly; `getBorrowers()` replaces an indexer at this size |
| Oracles / data | Chainlink AVAX/USD (Fuji); `NavOracle` publishers for gold, NAV and USD/TRY; `ComposedOracle` | Real feed where one exists on Fuji; no gold or TRY feed address could be confirmed on Fuji |
| AI / ML | N/A | The product has no AI component |
| Blockchain | Avalanche Fuji C-Chain | Fast finality; path to a bank-run L1 |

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

Scripts in `contracts/script/`: `deploy.sh local|fuji` (deploy, verify, sync addresses and ABIs to the frontend), `verify.sh` (re-run Snowtrace verification), `demo-flow.sh local|fuji` (the scenario in section 3.2), `refresh-prices.sh local|fuji` (republish the mock prices so they stay inside the 3-day freshness window).

**Environment variables:** variable names and what they are for. Values stay in your own `.env`, which is never committed.

| Variable | Required | What it is for |
|---|---|---|
| `FUJI_RPC_URL` | Yes | Fuji RPC endpoint |
| `PRIVATE_KEY` | Only to deploy | Fuji-only deployer key (admin, custodian, price publisher, demo liquidation desk) |
| `BORROWER_KEY` | Only for the CLI demo | Fuji-only key used as the demo customer |
| `NEXT_PUBLIC_FUJI_RPC_URL` | No | RPC the frontend reads from (`web/.env.local`) |
| `NEXT_PUBLIC_WC_PROJECT_ID` | No | Reown (WalletConnect) project id for mobile wallets |
| `NEXT_PUBLIC_ENABLE_LOCAL` | No | Shows the local anvil chain and one-click anvil accounts in development |

**Tests:** `cd contracts && forge test` runs 63 tests, including fuzz tests and a full gold-loan scenario: every function that moves funds (deposit, withdraw, redeem, post and withdraw collateral, borrow, repay, liquidate, withdraw reserves, faucet, onboarding, transfers, reserve-capped minting) with its failure paths.

## 12. Project structure

```text
.
├── contracts/          Foundry project
│   ├── src/            LendingPool, GoldToken, RWAToken, NavOracle, ComposedOracle, TestTRY
│   ├── test/           unit, failure-path, fuzz and scenario tests
│   ├── script/         Deploy.s.sol, deploy.sh, verify.sh, demo-flow.sh, refresh-prices.sh, setup.sh
│   └── deployments/    deployed addresses per chain
├── web/                Next.js frontend (src/generated is written by scripts/sync-web.mjs)
├── scripts/            check-submission.mjs (template), sync-web.mjs
├── docs/               PLAN.md, ROADMAP.md, SETUP.md, template guides
└── hackathon.json      facts for the jury and the judge tool
```

## 13. What works, what does not

| Feature | Status | Notes |
|---|---|---|
| TL credit pool: treasury vault, borrowing, interest, partial liquidation | ✅ Works | Deployed and verified on Fuji; scenario in section 3.2 |
| Gold, fund-share and AVAX collateral | ✅ Works | Per-asset LTV, threshold, bonus and staleness |
| Allowlist enforcement incl. liquidators | ✅ Works | Enforced by the tokens on every transfer |
| Gold proof of reserve | ✅ Works | Reserve attestation caps every mint; backing ratio readable on chain and in the Reserves tab |
| AVAX priced by Chainlink | ✅ Works | Live Fuji AVAX/USD × USD/TRY |
| Frontend | ✅ Works | Customer, treasury, risk desk, reserves; decoded revert reasons; finality time per transaction |
| tTRY TL deposit token | 🧪 Mocked | Test token with a faucet; in production a bank's tokenized deposit |
| tGOLD digital gold and its custodian attestation | 🧪 Mocked | Stands in for Takasbank BiGA; the deployer acts as custodian and self-onboarding replaces KYC |
| tPPF money-market fund share | 🧪 Mocked | A real fund cannot be issued at a hackathon; self-onboarding replaces KYC |
| Gold, NAV and USD/TRY prices | 🧪 Mocked | Published by the deployer instead of Chainlink XAU, the fund administrator and an FX feed. USD/TRY set to 50.67 (Bloomberg HT, 26 Nov 2026) |
| Bank-run permissioned L1 + ICTT | ❌ Not started | Next layer, decision on 4 Dec |

**Known limitations:** The mock prices go stale after 3 days and must be republished (`refresh-prices.sh`). Bad debt is recorded but not socialised. Each mock price has a single publisher. No repayment schedule: the loan is an open credit line.

**Next steps:** See [docs/ROADMAP.md](docs/ROADMAP.md): real price sources (Chainlink XAU/USD × USD/TRY, TEFAS NAV), Chainlink Proof of Reserve, a liquidation-warning bot, a bank-run permissioned L1, and a BiGA integration conversation with a pilot bank.

## 14. Team

| Name | Role in this project | GitHub | Contact (X / LinkedIn) |
|---|---|---|---|
| TODO | TODO | TODO | TODO |

**After the hackathon:** TODO

## 15. Anything else

**How do people do this today without Vaultline?** They roll credit-card debt, take an unsecured consumer loan at a higher rate, sell their gold at a jeweller or through their bank, or borrow from family. Gold-backed retail loans exist only as niche bank products.

**Why would a bank do it?** It turns savings it already custodies (gold accounts, fund shares) into a secured lending product with lower risk than unsecured card debt, keeps the TL on its own books, and settles collateral automatically.

**Why on chain?** Collateral, prices and liquidation rules are transparent and enforced by code; the gold backing is verifiable by anyone; and the same tokens can move between banks on a shared Avalanche L1 later.

## 16. License

MIT, see [LICENSE](LICENSE).

---

<sub>Built at the DeFi Hackathon by 4Vision × Team1 Türkiye. Started from the DeFi Hackathon template, based on the <a href="https://github.com/Team1-Turkiye/hackathon-template">Team1 Türkiye hackathon template</a>.</sub>
