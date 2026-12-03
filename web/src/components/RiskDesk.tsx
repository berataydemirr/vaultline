"use client";

import { useState } from "react";
import { useAccount, useReadContract, useReadContracts } from "wagmi";
import { formatUnits, maxUint256, parseUnits, type Address } from "viem";
import { lendingPoolAbi, navOracleAbi, testTryAbi } from "@/generated/abis";
import { aggregatorAbi } from "@/lib/assets";
import { ago, bps, fmtHF, fmtPrice, fmtTRY, hfTone } from "@/lib/format";
import { useAssets, useDeployment, type AssetState } from "@/lib/hooks";
import { useTx } from "@/lib/tx";
import { AddressLink, AmountInput, Button, Card, Notice } from "./ui";

export function RiskDesk() {
  return (
    <div className="space-y-5">
      <Oracles />
      <Borrowers />
    </div>
  );
}

// ---------------------------------------------------------------- oracles

type Feed = { label: string; address: Address; publishable: boolean; presets?: [string, number][]; note: string };

function Oracles() {
  const { d } = useDeployment();
  const { address } = useAccount();
  if (!d) return null;

  const feeds: Feed[] = [
    {
      label: "Gold, TL per gram",
      address: d.goldOracle,
      publishable: true,
      presets: [
        ["6,000", 6000],
        ["5,100 (−15%)", 5100],
      ],
      note: "Mock publisher. Production: Chainlink XAU/USD × USD/TRY, or the bank's own BiGA price.",
    },
    { label: "Money-market fund NAV", address: d.navOracle, publishable: true, note: "Mock publisher. Production: the fund's daily NAV from the portfolio manager (TEFAS)." },
    { label: "USD / TRY", address: d.usdTryOracle, publishable: true, note: "Mock publisher, set to 50.67 (Bloomberg HT, 26 Nov 2026)." },
    { label: "AVAX / USD (Chainlink)", address: d.avaxUsdFeed, publishable: false, note: "The live Chainlink price feed on Fuji." },
    { label: "AVAX / TRY (composed)", address: d.avaxTryOracle, publishable: false, note: "Chainlink AVAX/USD × USD/TRY. Takes the older of the two timestamps." },
  ];

  return (
    <Card
      title="Price feeds"
      subtitle="Every collateral is priced through a Chainlink-compatible feed. The pool refuses prices older than 3 days."
    >
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {feeds.map((f) => (
          <FeedCard key={f.address} f={f} me={address} />
        ))}
      </div>
    </Card>
  );
}

function FeedCard({ f, me }: { f: Feed; me?: Address }) {
  const { run, busy } = useTx();
  const [v, setV] = useState("");
  const { data } = useReadContracts({
    contracts: [
      { address: f.address, abi: aggregatorAbi, functionName: "latestRoundData" },
      { address: f.address, abi: aggregatorAbi, functionName: "decimals" },
    ],
    query: { refetchInterval: 5_000 },
  });
  const owner = useReadContract({ address: f.address, abi: navOracleAbi, functionName: "owner", query: { enabled: f.publishable } });
  const round = data?.[0]?.result as readonly [bigint, bigint, bigint, bigint, bigint] | undefined;
  const dec = (data?.[1]?.result as number | undefined) ?? 8;
  const isOwner = !!me && !!owner.data && owner.data.toLowerCase() === me.toLowerCase();

  const publish = (n: number | string, label: string) => {
    let raw: bigint;
    try {
      raw = parseUnits(String(n), 8);
    } catch {
      return;
    }
    return run(`Publish ${f.label}: ${label}`, { address: f.address, abi: navOracleAbi, functionName: "publish", args: [raw] });
  };

  return (
    <div className="rounded-xl border border-white/10 bg-black/20 p-3">
      <div className="flex items-baseline justify-between gap-2">
        <span className="text-sm font-medium text-white">{f.label}</span>
        <AddressLink address={f.address} />
      </div>
      <div className="mt-2 text-xl font-semibold tabular-nums text-white">
        {round ? (f.label.startsWith("AVAX / USD") ? `$${Number(formatUnits(round[1], dec)).toFixed(4)}` : fmtPrice(round[1], dec)) : "—"}
      </div>
      <div className="text-xs text-zinc-500">updated {round ? ago(round[3]) : "—"}</div>
      <p className="mt-2 text-xs text-zinc-400">{f.note}</p>
      {f.publishable &&
        (isOwner ? (
          <div className="mt-3 space-y-2">
            {f.presets && (
              <div className="flex flex-wrap gap-2">
                {f.presets.map(([label, n]) => (
                  <Button key={label} tone="ghost" disabled={busy} onClick={() => publish(n, label)}>
                    {label}
                  </Button>
                ))}
              </div>
            )}
            <div className="flex gap-2">
              <AmountInput value={v} onChange={setV} suffix="TL" />
              <Button disabled={busy || !v} onClick={() => publish(v, v)}>
                Publish
              </Button>
            </div>
          </div>
        ) : (
          <p className="mt-3 text-xs text-zinc-500">
            Only the publisher <AddressLink address={owner.data ?? "0x0"} /> can move this price, so visitors cannot crash it. The recorded liquidation run is linked in the README.
          </p>
        ))}
    </div>
  );
}

// ---------------------------------------------------------------- borrowers

type Row = {
  user: Address;
  collateralValue: bigint;
  liquidationLimit: bigint;
  debt: bigint;
  healthFactor: bigint;
  posted: bigint[];
};

function Borrowers() {
  const { d } = useDeployment();
  const { address } = useAccount();
  const { assets } = useAssets();
  const { run, busy } = useTx();
  const list = useReadContract({ address: d?.pool, abi: lendingPoolAbi, functionName: "getBorrowers", query: { enabled: !!d, refetchInterval: 10_000 } });
  const users = (list.data ?? []) as readonly Address[];
  const per = 1 + assets.length;
  const { data } = useReadContracts({
    contracts: d
      ? users.flatMap((u) => [
          { address: d.pool, abi: lendingPoolAbi, functionName: "getAccount", args: [u] } as const,
          ...assets.map((a) => ({ address: d.pool, abi: lendingPoolAbi, functionName: "collateralOf", args: [u, a.address] }) as const),
        ])
      : [],
    query: { enabled: !!d && users.length > 0, refetchInterval: 5_000 },
  });
  const tlAllowance = useReadContract({
    address: d?.tl,
    abi: testTryAbi,
    functionName: "allowance",
    args: address && d ? [address, d.pool] : undefined,
    query: { enabled: !!d && !!address },
  });

  if (!d) return null;

  const rows: Row[] = users
    .map((u, i) => {
      const acc = data?.[i * per]?.result as Omit<Row, "user" | "posted"> | undefined;
      if (!acc) return undefined;
      const posted = assets.map((_, j) => (data?.[i * per + 1 + j]?.result as bigint | undefined) ?? 0n);
      return { user: u, ...acc, posted };
    })
    .filter((r): r is Row => !!r && r.debt > 0n)
    .sort((a, b) => (a.healthFactor < b.healthFactor ? -1 : 1));

  async function liquidate(r: Row) {
    if (!d) return;
    const seize = pickSeize(r, assets);
    if (!seize) return;
    if ((tlAllowance.data ?? 0n) < r.debt) {
      const ok = await run("Approve tTRY for the desk", { address: d.tl, abi: testTryAbi, functionName: "approve", args: [d.pool, maxUint256] });
      if (!ok) return;
    }
    await run(`Liquidate ${r.user.slice(0, 8)}… (seize ${seize.symbol})`, {
      address: d.pool,
      abi: lendingPoolAbi,
      functionName: "liquidate",
      args: [r.user, seize.address, maxUint256],
    });
  }

  return (
    <Card
      title="Loan book"
      subtitle="Every open credit line, riskiest first. Below health factor 1 the desk repays up to 50% of the debt in TL and takes collateral worth that plus the asset's bonus."
    >
      {rows.length === 0 ? (
        <p className="text-sm text-zinc-500">No open loans right now.</p>
      ) : (
        <div className="-mx-2 overflow-x-auto">
          <table className="w-full min-w-[640px] text-sm">
            <thead className="text-left text-xs uppercase tracking-wide text-zinc-500">
              <tr>
                <th className="px-2 py-2 font-medium">Borrower</th>
                <th className="px-2 py-2 font-medium">Collateral</th>
                <th className="px-2 py-2 text-right font-medium">Value</th>
                <th className="px-2 py-2 text-right font-medium">Owes</th>
                <th className="px-2 py-2 text-right font-medium">Health</th>
                <th className="px-2 py-2" />
              </tr>
            </thead>
            <tbody>
              {rows.map((r) => {
                const unhealthy = r.healthFactor < 10n ** 18n;
                const seize = pickSeize(r, assets);
                const allowed = seize?.source === "wrap" || seize?.allowed;
                return (
                  <tr key={r.user} className="border-t border-white/5">
                    <td className="px-2 py-2">
                      <AddressLink address={r.user} />
                      {address && r.user.toLowerCase() === address.toLowerCase() && <span className="ml-1 text-xs text-zinc-500">(you)</span>}
                    </td>
                    <td className="px-2 py-2 text-xs text-zinc-400">
                      {assets
                        .map((a, j) => (r.posted[j] > 0n ? `${Number(formatUnits(r.posted[j], a.decimals)).toLocaleString("en-US", { maximumFractionDigits: 2 })} ${a.symbol}` : null))
                        .filter(Boolean)
                        .join(" · ")}
                    </td>
                    <td className="px-2 py-2 text-right tabular-nums">{fmtTRY(r.collateralValue, 18)}</td>
                    <td className="px-2 py-2 text-right tabular-nums">{fmtTRY(r.debt)}</td>
                    <td className={`px-2 py-2 text-right font-semibold tabular-nums ${hfTone(r.healthFactor)}`}>{fmtHF(r.healthFactor)}</td>
                    <td className="px-2 py-2 text-right">
                      {unhealthy ? (
                        <Button tone="danger" disabled={busy || !address || !allowed} onClick={() => liquidate(r)}>
                          Liquidate
                        </Button>
                      ) : (
                        <span className="text-xs text-zinc-500">healthy</span>
                      )}
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      )}
      <div className="mt-4">
        <Notice>
          Liquidators must be KYC-allowlisted on the permissioned token they receive, so only the bank&apos;s desk or onboarded parties can take
          gold or fund shares. Bonuses: {assets.map((a) => `${a.symbol} ${bps(a.liqBonusBps)}`).join(", ")}. The liquidator pays in tTRY (faucet on the
          Customer tab).
        </Notice>
      </div>
    </Card>
  );
}

/** Seize the collateral with the largest value in the position. */
function pickSeize(r: Row, assets: AssetState[]): AssetState | undefined {
  let best: AssetState | undefined;
  let bestV = -1;
  assets.forEach((a, j) => {
    const v = Number(formatUnits(r.posted[j], a.decimals)) * Number(formatUnits(a.price ?? 0n, 8));
    if (r.posted[j] > 0n && v > bestV) {
      best = a;
      bestV = v;
    }
  });
  return best;
}
