"use client";

import { useDeployment } from "@/lib/hooks";
import { AddressLink } from "./ui";

const LABELS: [keyof NonNullable<ReturnType<typeof useDeployment>["d"]>, string][] = [
  ["pool", "LendingPool (vlTRY vault)"],
  ["tl", "TestTRY: tokenized TL deposit (mock)"],
  ["gold", "GoldToken: digital gold + proof of reserve (mock BiGA)"],
  ["fund", "RWAToken: money-market fund share (mock)"],
  ["goldOracle", "Gold TL/g price (mock publisher)"],
  ["navOracle", "Fund NAV (mock publisher)"],
  ["usdTryOracle", "USD/TRY (mock publisher)"],
  ["avaxTryOracle", "ComposedOracle AVAX/TRY"],
  ["avaxUsdFeed", "Chainlink AVAX/USD (live)"],
  ["wavax", "WAVAX (Fuji)"],
];

export function Contracts() {
  const { d } = useDeployment();
  if (!d) return null;
  return (
    <section className="rounded-2xl border border-white/10 bg-white/[0.02] p-5">
      <h3 className="mb-3 text-sm font-semibold text-white">{d.chainId === 43113 ? "Contracts on Avalanche Fuji (verified on Snowtrace)" : `Contracts on local chain ${d.chainId}`}</h3>
      <ul className="grid gap-x-6 gap-y-2 sm:grid-cols-2">
        {LABELS.map(([k, label]) => (
          <li key={k} className="flex min-w-0 flex-wrap items-baseline justify-between gap-x-3 text-sm">
            <span className="text-zinc-400">{label}</span>
            <span className="break-all">
              <AddressLink address={d[k] as string} label={d[k] as string} />
            </span>
          </li>
        ))}
      </ul>
    </section>
  );
}
