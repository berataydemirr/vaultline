"use client";

import { useState } from "react";
import { ConnectButton } from "@rainbow-me/rainbowkit";
import { MarketOverview } from "@/components/MarketOverview";
import { CustomerPanel } from "@/components/CustomerPanel";
import { TreasuryPanel } from "@/components/TreasuryPanel";
import { RiskDesk } from "@/components/RiskDesk";
import { ReservesPanel } from "@/components/ReservesPanel";
import { Contracts } from "@/components/Contracts";
import { TxLog } from "@/components/TxLog";
import { DevConnect } from "@/components/DevConnect";

const TABS = [
  { id: "customer", label: "Customer", hint: "Ayşe pledges savings and draws TL" },
  { id: "treasury", label: "Treasury", hint: "The bank funds the pool" },
  { id: "risk", label: "Risk desk", hint: "Prices, loan book, liquidation" },
  { id: "reserves", label: "Reserves", hint: "Proof of reserve" },
] as const;
type Tab = (typeof TABS)[number]["id"];

export default function Home() {
  const [tab, setTab] = useState<Tab>("customer");

  return (
    <div className="min-h-screen pb-32">
      <header className="sticky top-0 z-30 border-b border-white/10 bg-[#0b0b0f]/85 backdrop-blur">
        <div className="mx-auto flex max-w-6xl items-center justify-between gap-3 px-4 py-3">
          <div className="flex items-center gap-2">
            <span className="grid h-8 w-8 place-items-center rounded-lg bg-[#e84142] text-sm font-bold text-white">V</span>
            <span className="text-lg font-semibold text-white">Vaultline</span>
            <span className="hidden rounded-full border border-amber-500/30 px-2 py-0.5 text-xs text-amber-300 sm:inline">Fuji testnet</span>
          </div>
          <div className="flex items-center gap-2">
            <DevConnect />
            <ConnectButton chainStatus="icon" showBalance={false} accountStatus={{ smallScreen: "avatar", largeScreen: "full" }} />
          </div>
        </div>
      </header>

      <main className="mx-auto max-w-6xl space-y-6 px-4 pt-8">
        <section className="space-y-4">
          <h1 className="max-w-3xl text-3xl font-semibold leading-tight text-white sm:text-4xl">
            Borrow TL against the gold you already own, without selling it.
          </h1>
          <p className="max-w-3xl text-zinc-400">
            Turkish households hold their savings in gold and money-market funds, yet when cash runs short they turn to credit cards or sell
            the gold. Vaultline is a credit line a bank runs on Avalanche: pledge digital gold, fund shares or AVAX, draw TL at once, repay
            when you can. The TL never leaves the bank&apos;s books, so no crypto is used for payment.
          </p>
          <div className="grid gap-3 sm:grid-cols-3">
            {[
              ["Your savings stay yours", "Pledged gold keeps its upside. Only the part needed to cover a loan below health factor 1 is ever sold."],
              ["Priced every second", "Chainlink-compatible feeds; stale prices are refused. Liquidation is partial (50%) with a fixed bonus."],
              ["Bank-grade rails", "KYC-allowlisted tokens, on-chain proof of reserve for gold, and sub-second finality on Avalanche."],
            ].map(([t, b]) => (
              <div key={t} className="rounded-xl border border-white/10 bg-white/[0.02] p-4">
                <div className="text-sm font-medium text-white">{t}</div>
                <p className="mt-1 text-xs text-zinc-400">{b}</p>
              </div>
            ))}
          </div>
        </section>

        <MarketOverview />

        <nav className="-mx-4 overflow-x-auto px-4">
          <div className="inline-flex gap-1 rounded-xl border border-white/10 bg-white/[0.02] p-1">
            {TABS.map((t) => (
              <button
                key={t.id}
                type="button"
                onClick={() => setTab(t.id)}
                className={`whitespace-nowrap rounded-lg px-4 py-2 text-left text-sm transition ${tab === t.id ? "bg-white/10 text-white" : "text-zinc-400 hover:text-zinc-200"}`}
              >
                <div className="font-medium">{t.label}</div>
                <div className="hidden text-xs text-zinc-500 md:block">{t.hint}</div>
              </button>
            ))}
          </div>
        </nav>

        {tab === "customer" && <CustomerPanel />}
        {tab === "treasury" && <TreasuryPanel />}
        {tab === "risk" && <RiskDesk />}
        {tab === "reserves" && <ReservesPanel />}

        <Contracts />

        <footer className="space-y-2 border-t border-white/10 pt-6 text-xs text-zinc-500">
          <p>
            Testnet demo built for the 4Vision × Team1 Türkiye DeFi Hackathon. Not a bank and not a financial product. Declared mocks: the TL
            deposit token (tTRY), digital gold (tGOLD) and its custodian attestation, the fund share (tPPF), and the gold, NAV and USD/TRY
            price publishers. AVAX is priced by the live Chainlink AVAX/USD feed on Fuji.
          </p>
          <p>
            <a className="underline hover:text-zinc-300" href="https://github.com/berataydemirr/vaultline" target="_blank" rel="noreferrer">
              Source on GitHub
            </a>
          </p>
        </footer>
      </main>
      <TxLog />
    </div>
  );
}
