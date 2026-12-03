"use client";

import { ConnectButton } from "@rainbow-me/rainbowkit";
import { MarketOverview } from "@/components/MarketOverview";

export default function Home() {
  return (
    <div className="min-h-screen bg-[#0b0b0f] text-zinc-200">
      <header className="border-b border-white/5">
        <div className="mx-auto flex max-w-6xl items-center justify-between px-4 py-3">
          <div className="flex items-center gap-2">
            <div className="h-7 w-7 rounded-lg bg-[#e84142]" />
            <span className="text-lg font-semibold text-white">Vaultline</span>
          </div>
          <ConnectButton chainStatus="icon" showBalance={false} />
        </div>
      </header>

      <main className="mx-auto max-w-6xl space-y-5 px-4 py-6">
        <section>
          <h1 className="text-2xl font-semibold text-white sm:text-3xl">Borrow against tokenized fund shares.</h1>
          <p className="mt-2 max-w-2xl text-zinc-400">
            Post tokenized money-market fund shares as collateral and draw stablecoins without selling them. Only
            allowlisted wallets can post, hold or liquidate the shares.
          </p>
        </section>

        <p className="rounded-xl border border-white/10 bg-white/[0.02] px-4 py-2 text-xs text-zinc-400">
          Testnet: tUSDC and the tMMF fund share are test tokens on Avalanche Fuji. The AVAX price comes from the live
          Chainlink feed.
        </p>

        <MarketOverview />
      </main>
    </div>
  );
}
