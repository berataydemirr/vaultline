"use client";

import { createContext, useCallback, useContext, useState, type ReactNode } from "react";
import { useQueryClient } from "@tanstack/react-query";
import { useAccount, useConfig } from "wagmi";
import { simulateContract, waitForTransactionReceipt, writeContract } from "wagmi/actions";
import { BaseError, ContractFunctionRevertedError, UserRejectedRequestError, type Abi, type Address, type Hash } from "viem";
import { composedOracleAbi, goldTokenAbi, lendingPoolAbi, navOracleAbi, rwaTokenAbi, testTryAbi } from "@/generated/abis";

export type TxEntry = {
  id: number;
  label: string;
  status: "pending" | "confirming" | "success" | "error";
  hash?: Hash;
  chainId: number;
  sentAt: number;
  /** Milliseconds from broadcast to receipt. */
  finalityMs?: number;
  error?: string;
};

export type TxRequest = {
  address: Address;
  abi: Abi | readonly unknown[];
  functionName: string;
  args?: readonly unknown[];
  value?: bigint;
};

// Every custom error any of our contracts can raise, so a revert inside a nested call
// (e.g. the token refusing a transfer during liquidate) still decodes to a name.
const errorAbi = [lendingPoolAbi, rwaTokenAbi, goldTokenAbi, navOracleAbi, composedOracleAbi, testTryAbi]
  .flat()
  .filter((x) => (x as { type: string }).type === "error");

const FRIENDLY: Record<string, string> = {
  Undercollateralized: "That would take the loan past the collateral's borrow limit.",
  NotEnoughLiquidity: "The bank's treasury does not have that much TL free in the pool right now.",
  Healthy: "This loan is healthy (health factor ≥ 1); it cannot be liquidated.",
  NotAllowed: "The receiving address is not KYC-allowlisted for this permissioned token. Onboard first.",
  AlreadyOnboarded: "This wallet is already onboarded.",
  DemoModeOff: "Testnet onboarding is switched off.",
  FaucetCoolingDown: "The tTRY faucet pays once per hour per wallet.",
  StalePrice: "The price feed is older than the pool accepts (3 days). The risk desk must publish a fresh price.",
  BadPrice: "The oracle returned a non-positive price.",
  ExceedsBalance: "That is more than you have posted.",
  ExceedsReserve: "Minting would exceed the custodian's attested gold reserve.",
  ZeroAmount: "Enter an amount above zero.",
  NotEnabled: "This collateral is not accepting deposits.",
  CapExceeded: "This collateral's supply cap is reached.",
  EnforcedPause: "The pool is paused by the bank.",
  OwnableUnauthorizedAccount: "Only the bank's risk desk (the oracle owner) can publish prices.",
  AccessControlUnauthorizedAccount: "This wallet lacks the role required for that action.",
  ERC20InsufficientBalance: "Wallet balance is too low.",
  ERC20InsufficientAllowance: "Allowance is too low.",
};

export function explainError(e: unknown): string {
  if (e instanceof BaseError) {
    if (e.walk((x) => x instanceof UserRejectedRequestError)) return "You rejected the request in your wallet.";
    const revert = e.walk((x) => x instanceof ContractFunctionRevertedError) as ContractFunctionRevertedError | null;
    const name = revert?.data?.errorName;
    if (name) return `${name}: ${FRIENDLY[name] ?? "the contract reverted."}`;
    if (revert?.reason) return revert.reason;
    return e.shortMessage;
  }
  return e instanceof Error ? e.message : String(e);
}

type Ctx = { entries: TxEntry[]; run: (label: string, req: TxRequest) => Promise<boolean>; busy: boolean };
const TxContext = createContext<Ctx | null>(null);

let nextId = 1;

export function TxProvider({ children }: { children: ReactNode }) {
  const config = useConfig();
  const { address, chainId } = useAccount();
  const queryClient = useQueryClient();
  const [entries, setEntries] = useState<TxEntry[]>([]);
  const [busy, setBusy] = useState(false);

  const patch = (id: number, p: Partial<TxEntry>) => setEntries((xs) => xs.map((x) => (x.id === id ? { ...x, ...p } : x)));

  const run = useCallback(
    async (label: string, req: TxRequest) => {
      const id = nextId++;
      const cid = chainId ?? 0;
      setEntries((xs) => [{ id, label, status: "pending" as const, chainId: cid, sentAt: Date.now() }, ...xs].slice(0, 12));
      setBusy(true);
      try {
        // Simulate first: a revert shows up here with its decoded name, before the wallet pops up.
        const { request } = await simulateContract(config, {
          ...req,
          abi: [...(req.abi as Abi), ...(errorAbi as Abi)],
          account: address,
        } as Parameters<typeof simulateContract>[1]);
        const hash = await writeContract(config, request as Parameters<typeof writeContract>[1]);
        const t0 = performance.now();
        patch(id, { status: "confirming", hash });
        const receipt = await waitForTransactionReceipt(config, { hash });
        const finalityMs = Math.round(performance.now() - t0);
        if (receipt.status !== "success") throw new Error("Transaction reverted on chain.");
        patch(id, { status: "success", finalityMs });
        await queryClient.invalidateQueries();
        return true;
      } catch (e) {
        patch(id, { status: "error", error: explainError(e) });
        return false;
      } finally {
        setBusy(false);
      }
    },
    [config, address, chainId, queryClient],
  );

  return <TxContext.Provider value={{ entries, run, busy }}>{children}</TxContext.Provider>;
}

export function useTx() {
  const c = useContext(TxContext);
  if (!c) throw new Error("useTx outside TxProvider");
  return c;
}
