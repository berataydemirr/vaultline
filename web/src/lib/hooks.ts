"use client";

import { useAccount, useBalance, useChainId, useReadContract, useReadContracts } from "wagmi";
import type { Address } from "viem";
import { lendingPoolAbi, rwaTokenAbi } from "@/generated/abis";
import { getDeployment } from "./chain";
import { assetsOf, type Asset } from "./assets";

const REFRESH = 5_000;

export function useDeployment() {
  const chainId = useChainId();
  const d = getDeployment(chainId);
  return { chainId, d, assets: d ? assetsOf(d) : [] };
}

export type AssetState = Asset & {
  ltvBps: number;
  liqThresholdBps: number;
  liqBonusBps: number;
  maxPriceAge: number;
  enabled: boolean;
  totalPosted?: bigint;
  price?: bigint; // 8 decimals, TL per unit
  priceError: boolean;
  wallet?: bigint;
  posted?: bigint;
  allowance?: bigint;
  allowed?: boolean; // KYC allowlisted on the permissioned token (always true for WAVAX)
  onboarded?: boolean;
};

/** Pool config, live price and the connected wallet's balances for every collateral. */
export function useAssets(): { assets: AssetState[]; refetch: () => void } {
  const { d, assets } = useDeployment();
  const { address } = useAccount();
  const user = (address ?? "0x0000000000000000000000000000000000000000") as Address;

  const contracts = d
    ? assets.flatMap((a) => [
        { address: d.pool, abi: lendingPoolAbi, functionName: "collaterals", args: [a.address] } as const,
        { address: d.pool, abi: lendingPoolAbi, functionName: "getPrice", args: [a.address] } as const,
        { address: a.address, abi: rwaTokenAbi, functionName: "balanceOf", args: [user] } as const,
        { address: d.pool, abi: lendingPoolAbi, functionName: "collateralOf", args: [user, a.address] } as const,
        { address: a.address, abi: rwaTokenAbi, functionName: "allowance", args: [user, d.pool] } as const,
        // WAVAX has no allowlist; these two calls fail for it and are ignored.
        { address: a.address, abi: rwaTokenAbi, functionName: "isAllowed", args: [user] } as const,
        { address: a.address, abi: rwaTokenAbi, functionName: "hasOnboarded", args: [user] } as const,
      ])
    : [];

  const { data, refetch } = useReadContracts({ contracts, allowFailure: true, query: { enabled: !!d, refetchInterval: REFRESH } });

  const out: AssetState[] = assets.map((a, i) => {
    const r = data?.slice(i * 7, i * 7 + 7);
    const cfg = r?.[0]?.result as readonly [boolean, boolean, Address, number, number, number, number, number, number, bigint, bigint] | undefined;
    const price = r?.[1]?.result as readonly [bigint, number] | undefined;
    const isPermissioned = a.source === "onboard";
    return {
      ...a,
      enabled: cfg?.[1] ?? false,
      ltvBps: cfg?.[5] ?? 0,
      liqThresholdBps: cfg?.[6] ?? 0,
      liqBonusBps: cfg?.[7] ?? 0,
      maxPriceAge: cfg?.[8] ?? 0,
      totalPosted: cfg?.[10],
      price: price?.[0],
      priceError: r?.[1]?.status === "failure",
      wallet: address ? (r?.[2]?.result as bigint | undefined) : undefined,
      posted: address ? (r?.[3]?.result as bigint | undefined) : undefined,
      allowance: address ? (r?.[4]?.result as bigint | undefined) : undefined,
      allowed: isPermissioned ? (r?.[5]?.result as boolean | undefined) : true,
      onboarded: isPermissioned ? (r?.[6]?.result as boolean | undefined) : undefined,
    };
  });
  return { assets: out, refetch };
}

export type AccountData = {
  collateralValue: bigint;
  borrowLimit: bigint;
  liquidationLimit: bigint;
  debt: bigint;
  healthFactor: bigint;
};

export function usePosition(user?: Address) {
  const { d } = useDeployment();
  const acct = useReadContract({
    address: d?.pool,
    abi: lendingPoolAbi,
    functionName: "getAccount",
    args: user ? [user] : undefined,
    query: { enabled: !!d && !!user, refetchInterval: REFRESH },
  });
  const avail = useReadContract({
    address: d?.pool,
    abi: lendingPoolAbi,
    functionName: "availableToBorrow",
    args: user ? [user] : undefined,
    query: { enabled: !!d && !!user, refetchInterval: REFRESH },
  });
  return { account: acct.data as AccountData | undefined, available: avail.data as bigint | undefined, error: acct.isError };
}

export function useMarket() {
  const { d } = useDeployment();
  return useReadContract({
    address: d?.pool,
    abi: lendingPoolAbi,
    functionName: "getMarket",
    query: { enabled: !!d, refetchInterval: REFRESH },
  });
}

export function useTokenBalance(token?: Address) {
  const { address } = useAccount();
  return useReadContract({
    address: token,
    abi: rwaTokenAbi,
    functionName: "balanceOf",
    args: address ? [address] : undefined,
    query: { enabled: !!token && !!address, refetchInterval: REFRESH },
  });
}

export function useNativeBalance() {
  const { address } = useAccount();
  return useBalance({ address, query: { enabled: !!address, refetchInterval: REFRESH } });
}
