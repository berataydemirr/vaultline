"use client";

import { useState } from "react";
import { useAccount, useReadContract } from "wagmi";
import { formatUnits, maxUint256, parseUnits } from "viem";
import { lendingPoolAbi, testTryAbi } from "@/generated/abis";
import { fmtPct, fmtTRY } from "@/lib/format";
import { useDeployment, useMarket, useTokenBalance } from "@/lib/hooks";
import { useTx } from "@/lib/tx";
import { AmountInput, Button, Card, Notice, Stat } from "./ui";

/** The bank's treasury side: funds the pool with tokenized TL deposits and earns the borrowers' interest. */
export function TreasuryPanel() {
  const { address } = useAccount();
  const { d } = useDeployment();
  const { run, busy } = useTx();
  const { data: m } = useMarket();
  const tl = useTokenBalance(d?.tl);
  const shares = useTokenBalance(d?.pool);
  const value = useReadContract({
    address: d?.pool,
    abi: lendingPoolAbi,
    functionName: "convertToAssets",
    args: [shares.data ?? 0n],
    query: { enabled: !!d && shares.data !== undefined, refetchInterval: 5_000 },
  });
  const shareDec = useReadContract({ address: d?.pool, abi: lendingPoolAbi, functionName: "decimals", query: { enabled: !!d } });
  const maxW = useReadContract({
    address: d?.pool,
    abi: lendingPoolAbi,
    functionName: "maxWithdraw",
    args: address ? [address] : undefined,
    query: { enabled: !!d && !!address, refetchInterval: 5_000 },
  });
  const allowance = useReadContract({
    address: d?.tl,
    abi: testTryAbi,
    functionName: "allowance",
    args: address && d ? [address, d.pool] : undefined,
    query: { enabled: !!d && !!address, refetchInterval: 5_000 },
  });
  const [mode, setMode] = useState<"deposit" | "withdraw">("deposit");
  const [amt, setAmt] = useState("");

  if (!d) return null;
  if (!address) return <Notice>Connect a wallet to act as the bank&apos;s treasury.</Notice>;

  let parsed: bigint | undefined;
  try {
    parsed = amt && Number(amt) > 0 ? parseUnits(amt, 6) : undefined;
  } catch {
    parsed = undefined;
  }

  async function submit() {
    if (!d || !address || !parsed) return;
    if (mode === "deposit") {
      if ((allowance.data ?? 0n) < parsed) {
        const ok = await run("Approve tTRY", { address: d.tl, abi: testTryAbi, functionName: "approve", args: [d.pool, maxUint256] });
        if (!ok) return;
      }
      const ok = await run(`Treasury supplies ${fmtTRY(parsed)}`, { address: d.pool, abi: lendingPoolAbi, functionName: "deposit", args: [parsed, address] });
      if (ok) setAmt("");
    } else {
      const ok = await run(`Treasury withdraws ${fmtTRY(parsed)}`, {
        address: d.pool,
        abi: lendingPoolAbi,
        functionName: "withdraw",
        args: [parsed, address, address],
      });
      if (ok) setAmt("");
    }
  }

  return (
    <div className="grid gap-5 lg:grid-cols-2">
      <Card
        title="Treasury position"
        subtitle="The pool is an ERC-4626 vault. Supplying tTRY mints vlTRY shares that grow as borrowers pay interest."
      >
        <dl className="grid grid-cols-2 gap-4">
          <Stat label="tTRY in wallet" value={fmtTRY(tl.data)} />
          <Stat label="vlTRY shares" value={shares.data !== undefined ? Number(formatUnits(shares.data, shareDec.data ?? 6)).toLocaleString("en-US", { maximumFractionDigits: 2 }) : "—"} />
          <Stat label="Worth" value={fmtTRY(value.data, 6, 2)} />
          <Stat label="Earning" value={fmtPct(m?.supplyRate)} hint="borrow APR × utilization, less the reserve factor" />
        </dl>
      </Card>
      <Card title="Supply or withdraw TL">
        <div className="mb-3 inline-flex rounded-lg border border-white/10 p-0.5 text-sm">
          {(["deposit", "withdraw"] as const).map((x) => (
            <button
              key={x}
              type="button"
              onClick={() => {
                setMode(x);
                setAmt("");
              }}
              className={`rounded-md px-3 py-1 ${mode === x ? "bg-white/10 text-white" : "text-zinc-400"}`}
            >
              {x === "deposit" ? "Supply" : "Withdraw"}
            </button>
          ))}
        </div>
        <div className="flex gap-2">
          <AmountInput
            value={amt}
            onChange={setAmt}
            suffix="TL"
            onMax={() => {
              const v = mode === "deposit" ? tl.data : maxW.data;
              if (v !== undefined) setAmt(formatUnits(v, 6));
            }}
          />
          <Button disabled={busy || !parsed} onClick={submit}>
            {mode === "deposit" ? "Supply" : "Withdraw"}
          </Button>
        </div>
        <p className="mt-2 text-xs text-zinc-500">
          {mode === "deposit"
            ? "Get test TL from the faucet on the Customer tab."
            : `Withdrawable now: ${fmtTRY(maxW.data)} (limited by TL not lent out).`}
        </p>
      </Card>
    </div>
  );
}
