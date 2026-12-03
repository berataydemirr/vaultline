"use client";

import { useChainId, useReadContract } from "wagmi";
import { formatUnits } from "viem";
import { lendingPoolAbi } from "@/generated/abis";
import { getDeployment } from "@/lib/chain";

const usd = (v: bigint | undefined, decimals: number) =>
  v === undefined
    ? "—"
    : new Intl.NumberFormat("en-US", { style: "currency", currency: "USD", maximumFractionDigits: 0 }).format(
        Number(formatUnits(v, decimals)),
      );
const pct = (wad: bigint | undefined) => (wad === undefined ? "—" : `${(Number(formatUnits(wad, 18)) * 100).toFixed(2)}%`);

/** Live market numbers read straight from the deployed LendingPool. */
export function MarketOverview() {
  const chainId = useChainId();
  const d = getDeployment(chainId);
  const { data: m, isError } = useReadContract({
    address: d?.pool,
    abi: lendingPoolAbi,
    functionName: "getMarket",
    query: { enabled: !!d, refetchInterval: 4_000 },
  });

  if (!d) {
    return (
      <div className="rounded-2xl border border-amber-500/30 bg-amber-500/5 p-5 text-amber-200">
        Contracts are not deployed on this network yet. Switch to Avalanche Fuji.
      </div>
    );
  }

  const stats = [
    ["Supplied", usd(m?.totalAssets, 6)],
    ["Borrowed", usd(m?.totalDebt, 6)],
    ["Utilization", pct(m?.utilization)],
    ["Borrow APR", pct(m?.borrowRate)],
    ["Supply APR", pct(m?.supplyRate)],
    ["Borrowers", m ? m.borrowerCount.toString() : "—"],
  ];

  return (
    <section className="rounded-2xl border border-white/10 bg-white/[0.03] p-5">
      <h2 className="mb-4 text-base font-semibold text-white">Market</h2>
      {isError ? (
        <p className="text-sm text-red-400">Could not read the pool on this network.</p>
      ) : (
        <dl className="grid grid-cols-2 gap-5 sm:grid-cols-3">
          {stats.map(([label, value]) => (
            <div key={label}>
              <dt className="text-xs uppercase tracking-wide text-zinc-500">{label}</dt>
              <dd className="mt-1 text-lg font-semibold tabular-nums text-white">{value}</dd>
            </div>
          ))}
        </dl>
      )}
    </section>
  );
}
