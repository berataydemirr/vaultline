"use client";

import { fmtPct, fmtTRY } from "@/lib/format";
import { useDeployment, useMarket } from "@/lib/hooks";
import { Card, Notice, Stat } from "./ui";

/** Live pool numbers read straight from the deployed LendingPool. */
export function MarketOverview() {
  const { d } = useDeployment();
  const { data: m, isError } = useMarket();

  if (!d) return <Notice tone="warn">Contracts are not deployed on this network. Switch your wallet to Avalanche Fuji.</Notice>;

  return (
    <Card title="TL credit pool" subtitle="Funded by the bank's treasury in tokenized TL deposits (tTRY). Read live from Fuji every 5 s.">
      {isError ? (
        <p className="text-sm text-red-400">Could not read the pool on this network.</p>
      ) : (
        <dl className="grid grid-cols-2 gap-5 sm:grid-cols-3 lg:grid-cols-6">
          <Stat label="Supplied" value={fmtTRY(m?.totalAssets)} />
          <Stat label="Lent out" value={fmtTRY(m?.totalDebt)} />
          <Stat label="Utilization" value={fmtPct(m?.utilization)} />
          <Stat label="Borrow APR" value={fmtPct(m?.borrowRate)} hint="rises with utilization" />
          <Stat label="Treasury APR" value={fmtPct(m?.supplyRate)} />
          <Stat label="Borrowers" value={m ? m.borrowerCount.toString() : "—"} />
        </dl>
      )}
    </Card>
  );
}
