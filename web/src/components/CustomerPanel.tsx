"use client";

import { useState } from "react";
import { useAccount, useReadContract } from "wagmi";
import { formatUnits, maxUint256, parseUnits } from "viem";
import { lendingPoolAbi, rwaTokenAbi, testTryAbi } from "@/generated/abis";
import { wavaxAbi, type AssetKey } from "@/lib/assets";
import { bps, fmtAmount, fmtHF, fmtPrice, fmtTRY, hfTone } from "@/lib/format";
import { useAssets, useDeployment, useNativeBalance, usePosition, useTokenBalance, type AssetState } from "@/lib/hooks";
import { useTx } from "@/lib/tx";
import { AmountInput, Button, Card, Notice, Stat } from "./ui";

const toNum = (v: bigint | undefined, dec: number) => (v === undefined ? 0 : Number(formatUnits(v, dec)));

function parse(v: string, dec: number): bigint | undefined {
  try {
    if (!v || Number(v) <= 0) return undefined;
    return parseUnits(v, dec);
  } catch {
    return undefined;
  }
}

export function CustomerPanel() {
  const { address } = useAccount();
  const { d } = useDeployment();
  const { assets } = useAssets();
  const { account, available } = usePosition(address);

  if (!d) return null;
  if (!address) return <Notice>Connect a wallet on Avalanche Fuji to open a credit line. Gas is paid in test AVAX from the Fuji faucet.</Notice>;

  return (
    <div className="grid gap-5 lg:grid-cols-5">
      <div className="space-y-5 lg:col-span-3">
        <Onboarding assets={assets} />
        <Collateral assets={assets} />
      </div>
      <div className="space-y-5 lg:col-span-2">
        <Position assets={assets} account={account} available={available} />
        <BorrowRepay account={account} available={available} />
        <WhatIf assets={assets} debt={account?.debt} />
      </div>
    </div>
  );
}

// ---------------------------------------------------------------- onboarding

function Onboarding({ assets }: { assets: AssetState[] }) {
  const { d } = useDeployment();
  const { run, busy } = useTx();
  const native = useNativeBalance();
  const tl = useTokenBalance(d?.tl);
  const [wrap, setWrap] = useState("");
  const gold = assets.find((a) => a.key === "gold");
  const fund = assets.find((a) => a.key === "fund");
  if (!d) return null;

  const wrapAmt = parse(wrap, 18);

  return (
    <Card
      title="1 · Your savings"
      subtitle="On a real deployment these come from the bank's KYC and your existing gold or fund account. On testnet, one click gives you a sample."
    >
      <div className="grid gap-3 sm:grid-cols-2">
        {[gold, fund].map((a) =>
          a ? (
            <div key={a.key} className="rounded-xl border border-white/10 bg-black/20 p-3">
              <div className="flex items-center justify-between gap-2">
                <span className="text-sm font-medium text-white">{a.name}</span>
                <span className="text-xs text-zinc-400">
                  {fmtAmount(a.wallet, a.decimals)} {a.unit}
                </span>
              </div>
              <p className="mt-1 text-xs text-zinc-500">{a.blurb}</p>
              <Button
                className="mt-3 w-full"
                tone={a.onboarded ? "ghost" : "primary"}
                disabled={busy || a.onboarded}
                onClick={() => run(`KYC + receive ${a.symbol}`, { address: a.address, abi: rwaTokenAbi, functionName: "demoOnboard" })}
              >
                {a.onboarded ? "Onboarded ✓" : a.key === "gold" ? "KYC + get 100 g gold" : "KYC + get 500k fund shares"}
              </Button>
            </div>
          ) : null,
        )}
        <div className="rounded-xl border border-white/10 bg-black/20 p-3">
          <div className="flex items-center justify-between gap-2">
            <span className="text-sm font-medium text-white">AVAX</span>
            <span className="text-xs text-zinc-400">{native.data ? fmtAmount(native.data.value, 18, 3) : "—"} AVAX in wallet</span>
          </div>
          <p className="mt-1 text-xs text-zinc-500">Wrap AVAX to WAVAX to post it. Keep a little for gas.</p>
          <div className="mt-3 flex gap-2">
            <AmountInput value={wrap} onChange={setWrap} suffix="AVAX" />
            <Button
              disabled={busy || !wrapAmt}
              onClick={() => wrapAmt && run(`Wrap ${wrap} AVAX`, { address: d.wavax, abi: wavaxAbi, functionName: "deposit", value: wrapAmt }).then((ok) => ok && setWrap(""))}
            >
              Wrap
            </Button>
          </div>
        </div>
        <div className="rounded-xl border border-white/10 bg-black/20 p-3">
          <div className="flex items-center justify-between gap-2">
            <span className="text-sm font-medium text-white">TL account (tTRY)</span>
            <span className="text-xs text-zinc-400">{fmtTRY(tl.data)}</span>
          </div>
          <p className="mt-1 text-xs text-zinc-500">Tokenized TL deposit at the bank. Loans pay out here; you repay from here.</p>
          <Button className="mt-3 w-full" tone="ghost" disabled={busy} onClick={() => run("tTRY faucet (+100,000 TL)", { address: d.tl, abi: testTryAbi, functionName: "faucet" })}>
            Test faucet: +100,000 TL
          </Button>
        </div>
      </div>
    </Card>
  );
}

// ---------------------------------------------------------------- collateral

function Collateral({ assets }: { assets: AssetState[] }) {
  return (
    <Card title="2 · Pledge collateral" subtitle="Pledged savings stay yours and keep their value. You can take them back once the loan allows it.">
      <div className="space-y-3">
        {assets.map((a) => (
          <CollateralRow key={a.key} a={a} />
        ))}
      </div>
    </Card>
  );
}

function CollateralRow({ a }: { a: AssetState }) {
  const { d } = useDeployment();
  const { run, busy } = useTx();
  const [amt, setAmt] = useState("");
  if (!d) return null;
  const parsed = parse(amt, a.decimals);
  const value = a.posted !== undefined && a.price !== undefined ? (a.posted * a.price) / 10n ** 8n : undefined; // 18-dec TL

  async function deposit() {
    if (!parsed || !d) return;
    if ((a.allowance ?? 0n) < parsed) {
      const ok = await run(`Approve ${a.symbol}`, { address: a.address, abi: rwaTokenAbi, functionName: "approve", args: [d.pool, maxUint256] });
      if (!ok) return;
    }
    const ok = await run(`Pledge ${amt} ${a.unit} ${a.symbol}`, { address: d.pool, abi: lendingPoolAbi, functionName: "depositCollateral", args: [a.address, parsed] });
    if (ok) setAmt("");
  }

  async function withdraw() {
    if (!d) return;
    const all = !parsed || (a.posted !== undefined && parsed >= a.posted);
    const ok = await run(`Release ${all ? "all" : amt} ${a.symbol}`, {
      address: d.pool,
      abi: lendingPoolAbi,
      functionName: "withdrawCollateral",
      args: [a.address, all ? maxUint256 : parsed],
    });
    if (ok) setAmt("");
  }

  const needsKyc = a.source === "onboard" && a.allowed === false;

  return (
    <div className="rounded-xl border border-white/10 bg-black/20 p-3">
      <div className="flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1">
        <div className="text-sm font-medium text-white">
          {a.name} <span className="text-xs text-zinc-500">{a.symbol}</span>
        </div>
        <div className="text-xs text-zinc-400">
          {a.priceError ? <span className="text-red-400">price unavailable</span> : <>{fmtPrice(a.price)} / {a.unit === "shares" ? "share" : a.unit}</>}
          {" · "}LTV {bps(a.ltvBps)} · liquidation at {bps(a.liqThresholdBps)}
        </div>
      </div>
      <div className="mt-2 grid grid-cols-3 gap-2 text-xs">
        <div>
          <div className="text-zinc-500">Wallet</div>
          <div className="tabular-nums text-zinc-200">{fmtAmount(a.wallet, a.decimals)}</div>
        </div>
        <div>
          <div className="text-zinc-500">Pledged</div>
          <div className="tabular-nums text-zinc-200">{fmtAmount(a.posted, a.decimals)}</div>
        </div>
        <div>
          <div className="text-zinc-500">Value</div>
          <div className="tabular-nums text-zinc-200">{fmtTRY(value, 18)}</div>
        </div>
      </div>
      {needsKyc ? (
        <p className="mt-3 text-xs text-amber-300">Permissioned token: complete KYC above before pledging.</p>
      ) : (
        <div className="mt-3 flex flex-wrap gap-2">
          <AmountInput
            value={amt}
            onChange={setAmt}
            suffix={a.unit}
            onMax={() => a.wallet !== undefined && setAmt(formatUnits(a.wallet, a.decimals))}
            maxLabel="Wallet"
          />
          <Button disabled={busy || !parsed || (a.wallet ?? 0n) < (parsed ?? 0n)} onClick={deposit}>
            Pledge
          </Button>
          <Button tone="ghost" disabled={busy || !a.posted} onClick={withdraw}>
            {parsed ? "Release" : "Release all"}
          </Button>
        </div>
      )}
    </div>
  );
}

// ---------------------------------------------------------------- position

function Position({ assets, account, available }: { assets: AssetState[]; account?: ReturnType<typeof usePosition>["account"]; available?: bigint }) {
  const hf = account?.healthFactor;
  const hfNum = hf === undefined || hf > 10n ** 24n ? Infinity : Number(formatUnits(hf, 18));
  const hasDebt = (account?.debt ?? 0n) > 0n;
  const drop = hasDebt && isFinite(hfNum) && hfNum > 1 ? (1 - 1 / hfNum) * 100 : undefined;
  const gold = assets.find((a) => a.key === "gold");
  const goldLiq = liquidationPrice(assets, account?.debt, "gold");
  const bar = Math.max(0, Math.min(100, isFinite(hfNum) ? ((hfNum - 0.8) / (2 - 0.8)) * 100 : 100));

  return (
    <Card title="Your credit line">
      <dl className="grid grid-cols-2 gap-4">
        <Stat label="Collateral value" value={fmtTRY(account?.collateralValue, 18)} />
        <Stat label="Credit limit" value={fmtTRY(account?.borrowLimit, 18)} />
        <Stat label="You owe" value={fmtTRY(account?.debt, 6, 2)} hint="interest accrues every second" />
        <Stat label="Available now" value={fmtTRY(available)} />
      </dl>
      <div className="mt-5">
        <div className="flex items-baseline justify-between">
          <span className="text-xs uppercase tracking-wide text-zinc-500">Health factor</span>
          <span className={`text-2xl font-semibold tabular-nums ${hfTone(hf)}`}>{fmtHF(hf)}</span>
        </div>
        <div className="mt-2 h-2 overflow-hidden rounded-full bg-white/10">
          <div className={`h-full ${hfNum < 1 ? "bg-red-500" : hfNum < 1.1 ? "bg-amber-400" : "bg-emerald-500"}`} style={{ width: `${bar}%` }} />
        </div>
        <p className="mt-2 text-xs text-zinc-400">
          {!hasDebt
            ? "No loan yet. Below 1.00 the bank's desk may repay up to half the loan and take collateral at a discount."
            : hfNum < 1
              ? "Below 1.00: this loan can be partly liquidated now."
              : `Collateral prices can fall ${drop?.toFixed(1)}% before liquidation.`}
          {goldLiq !== undefined && gold?.price && hasDebt && ` Gold liquidation price: ${fmtPrice(BigInt(Math.round(goldLiq * 1e8)))} / g.`}
        </p>
      </div>
    </Card>
  );
}

/** Price of one asset at which HF hits 1, holding the others fixed. */
function liquidationPrice(assets: AssetState[], debt: bigint | undefined, key: AssetKey): number | undefined {
  const target = assets.find((a) => a.key === key);
  if (!target || !debt || !target.posted) return undefined;
  const debtTl = toNum(debt, 6);
  let other = 0;
  for (const a of assets) {
    if (a.key === key) continue;
    other += toNum(a.posted, a.decimals) * toNum(a.price, 8) * (a.liqThresholdBps / 10_000);
  }
  const p = (debtTl - other) / (toNum(target.posted, target.decimals) * (target.liqThresholdBps / 10_000));
  return p > 0 ? p : undefined;
}

// ---------------------------------------------------------------- borrow / repay

function BorrowRepay({ account, available }: { account?: ReturnType<typeof usePosition>["account"]; available?: bigint }) {
  const { d } = useDeployment();
  const { address } = useAccount();
  const { run, busy } = useTx();
  const tl = useTokenBalance(d?.tl);
  const allowance = useReadContract({
    address: d?.tl,
    abi: rwaTokenAbi,
    functionName: "allowance",
    args: address && d ? [address, d.pool] : undefined,
    query: { enabled: !!address && !!d, refetchInterval: 5_000 },
  });
  const [mode, setMode] = useState<"borrow" | "repay">("borrow");
  const [amt, setAmt] = useState("");
  if (!d) return null;
  const parsed = parse(amt, 6);

  // Interest accrues between the read and the transaction, so "max" leaves a 0.5% margin.
  const safeMax = available !== undefined ? (available * 995n) / 1000n : undefined;
  const newHf =
    mode === "borrow" && parsed && account
      ? toNum(account.liquidationLimit, 18) / (toNum(account.debt, 6) + toNum(parsed, 6))
      : undefined;

  async function submit() {
    if (!d) return;
    if (mode === "borrow") {
      if (!parsed) return;
      const ok = await run(`Draw ${fmtTRY(parsed)}`, { address: d.pool, abi: lendingPoolAbi, functionName: "borrow", args: [parsed] });
      if (ok) setAmt("");
    } else {
      const all = !parsed || (account && parsed >= account.debt);
      const need = all ? (account?.debt ?? 0n) + (account?.debt ?? 0n) / 1000n : parsed!;
      if ((allowance.data ?? 0n) < need) {
        const ok = await run("Approve tTRY", { address: d.tl, abi: testTryAbi, functionName: "approve", args: [d.pool, maxUint256] });
        if (!ok) return;
      }
      const ok = await run(all ? "Repay the whole loan" : `Repay ${fmtTRY(parsed)}`, {
        address: d.pool,
        abi: lendingPoolAbi,
        functionName: "repay",
        args: [all ? maxUint256 : parsed, address],
      });
      if (ok) setAmt("");
    }
  }

  return (
    <Card title="3 · Draw or repay TL">
      <div className="mb-3 inline-flex rounded-lg border border-white/10 p-0.5 text-sm">
        {(["borrow", "repay"] as const).map((m) => (
          <button
            key={m}
            type="button"
            onClick={() => {
              setMode(m);
              setAmt("");
            }}
            className={`rounded-md px-3 py-1 ${mode === m ? "bg-white/10 text-white" : "text-zinc-400"}`}
          >
            {m === "borrow" ? "Draw" : "Repay"}
          </button>
        ))}
      </div>
      <div className="flex gap-2">
        <AmountInput
          value={amt}
          onChange={setAmt}
          suffix="TL"
          onMax={() => {
            if (mode === "borrow" && safeMax !== undefined) setAmt(formatUnits(safeMax, 6).split(".")[0]);
            if (mode === "repay") setAmt("");
          }}
          maxLabel={mode === "borrow" ? "Max" : "All"}
          placeholder={mode === "repay" ? "empty = repay all" : "0"}
        />
        <Button disabled={busy || (mode === "borrow" ? !parsed : !account?.debt)} onClick={submit}>
          {mode === "borrow" ? "Draw" : "Repay"}
        </Button>
      </div>
      <p className="mt-2 text-xs text-zinc-500">
        {mode === "borrow"
          ? newHf !== undefined
            ? `Health factor after: ${isFinite(newHf) ? newHf.toFixed(3) : "∞"}${newHf < 1.05 ? " (very close to liquidation)" : ""}`
            : "Paid into your TL account at once. A C-Chain block is final in about a second."
          : `TL in wallet: ${fmtTRY(tl.data)}. Repaying all also clears the interest accrued to the second.`}
      </p>
    </Card>
  );
}

// ---------------------------------------------------------------- what-if

function WhatIf({ assets, debt }: { assets: AssetState[]; debt?: bigint }) {
  const gold = assets.find((a) => a.key === "gold");
  const [shift, setShift] = useState(0); // percent change in gold price
  if (!gold?.price || !debt) {
    return (
      <Card title="What if gold moves?" subtitle="Pledge gold and draw a loan to see how a price move changes your health factor.">
        <p className="text-xs text-zinc-500">Nothing to simulate yet.</p>
      </Card>
    );
  }
  let liq = 0;
  for (const a of assets) {
    const px = toNum(a.price, 8) * (a.key === "gold" ? 1 + shift / 100 : 1);
    liq += toNum(a.posted, a.decimals) * px * (a.liqThresholdBps / 10_000);
  }
  const hf = liq / toNum(debt, 6);
  const tone = hf < 1 ? "text-red-400" : hf < 1.1 ? "text-amber-400" : "text-emerald-400";
  return (
    <Card title="What if gold moves?" subtitle="A local simulation from the live on-chain numbers. Nothing is sent.">
      <input type="range" min={-40} max={20} value={shift} onChange={(e) => setShift(Number(e.target.value))} className="w-full accent-[#e84142]" />
      <div className="mt-2 flex items-baseline justify-between text-sm">
        <span className="text-zinc-400">
          Gold {shift >= 0 ? "+" : ""}
          {shift}% → {fmtPrice(BigInt(Math.round(toNum(gold.price, 8) * (1 + shift / 100) * 1e8)))} / g
        </span>
        <span className={`font-semibold tabular-nums ${tone}`}>HF {hf.toFixed(3)}</span>
      </div>
      {hf < 1 && <p className="mt-2 text-xs text-red-300">At this price the desk could repay up to half the loan and take that value plus a {bps(gold.liqBonusBps)} bonus in gold. The rest of your gold stays yours.</p>}
    </Card>
  );
}
