"use client";

import { useReadContracts } from "wagmi";
import { formatUnits } from "viem";
import { goldTokenAbi } from "@/generated/abis";
import { ago, bps, fmtAmount, fmtTRY } from "@/lib/format";
import { useAssets, useDeployment } from "@/lib/hooks";
import { AddressLink, Card, Stat } from "./ui";

/** Proof of reserve for the gold token, and what sits in the pool as collateral. */
export function ReservesPanel() {
  const { d } = useDeployment();
  const { assets } = useAssets();
  const { data } = useReadContracts({
    contracts: d
      ? [
          { address: d.gold, abi: goldTokenAbi, functionName: "reserveGrams" },
          { address: d.gold, abi: goldTokenAbi, functionName: "totalSupply" },
          { address: d.gold, abi: goldTokenAbi, functionName: "backingRatio" },
          { address: d.gold, abi: goldTokenAbi, functionName: "isFullyBacked" },
          { address: d.gold, abi: goldTokenAbi, functionName: "reserveReport" },
          { address: d.gold, abi: goldTokenAbi, functionName: "reserveUpdatedAt" },
        ]
      : [],
    query: { enabled: !!d, refetchInterval: 10_000 },
  });
  if (!d) return null;

  const [reserve, supply, ratio, backed, report, at] = (data ?? []).map((x) => x.result) as [
    bigint | undefined,
    bigint | undefined,
    bigint | undefined,
    boolean | undefined,
    string | undefined,
    bigint | undefined,
  ];
  const r = ratio === undefined ? undefined : Number(formatUnits(ratio, 18));
  const ratioText =
    r === undefined ? "—" : r > 1e12 ? "∞ (nothing minted)" : r >= 10 ? `${Math.floor(r).toLocaleString("en-US")}× supply` : `${(r * 100).toFixed(1)}%`;

  return (
    <div className="grid gap-5 lg:grid-cols-2">
      <Card
        title="Gold proof of reserve"
        subtitle="The custodian attests the grams it holds on chain. The token contract refuses any mint that would push supply above that number."
        right={
          backed === undefined ? null : (
            <span className={`rounded-full px-2.5 py-1 text-xs font-medium ${backed ? "bg-emerald-500/15 text-emerald-300" : "bg-red-500/15 text-red-300"}`}>
              {backed ? "Fully backed" : "Under-backed"}
            </span>
          )
        }
      >
        <dl className="grid grid-cols-2 gap-4">
          <Stat label="Attested reserve" value={`${fmtAmount(reserve, 18, 0)} g`} />
          <Stat label="Tokens in circulation" value={`${fmtAmount(supply, 18, 2)} g`} />
          <Stat label="Backing ratio" value={ratioText} />
          <Stat label="Last attestation" value={ago(at)} />
        </dl>
        <p className="mt-4 break-words text-xs text-zinc-400">Report: {report ?? "—"}</p>
        <p className="mt-2 text-xs text-zinc-500">
          Contract <AddressLink address={d.gold} />. On testnet the deployer acts as custodian (declared mock). In production this would be the
          custodian&apos;s signed statement, or a Chainlink Proof of Reserve feed.
        </p>
      </Card>
      <Card title="Collateral held by the pool" subtitle="Pledged savings sit in the pool contract, not with a middleman.">
        <div className="space-y-3">
          {assets.map((a) => {
            const v = a.totalPosted !== undefined && a.price !== undefined ? (a.totalPosted * a.price) / 10n ** 8n : undefined;
            return (
              <div key={a.key} className="flex flex-wrap items-baseline justify-between gap-2 rounded-xl border border-white/10 bg-black/20 p-3">
                <div>
                  <div className="text-sm font-medium text-white">{a.name}</div>
                  <div className="text-xs text-zinc-500">
                    LTV {bps(a.ltvBps)} · liquidation {bps(a.liqThresholdBps)} · bonus {bps(a.liqBonusBps)} · <AddressLink address={a.address} />
                  </div>
                </div>
                <div className="text-right">
                  <div className="tabular-nums text-white">
                    {fmtAmount(a.totalPosted, a.decimals)} {a.unit}
                  </div>
                  <div className="text-xs tabular-nums text-zinc-500">
                    ≈ {fmtTRY(v, 18)}
                  </div>
                </div>
              </div>
            );
          })}
        </div>
      </Card>
    </div>
  );
}
