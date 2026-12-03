import { connectorsForWallets } from "@rainbow-me/rainbowkit";
import { coreWallet, injectedWallet, metaMaskWallet, rabbyWallet, walletConnectWallet } from "@rainbow-me/rainbowkit/wallets";
import { avalancheFuji, foundry } from "wagmi/chains";
import { createConfig, http } from "wagmi";
import { mock } from "wagmi/connectors";
import type { Address } from "viem";
import { deployments } from "@/generated/deployments";

/** Local anvil chain and its unlocked accounts; only when NEXT_PUBLIC_ENABLE_LOCAL=true (never on Vercel). */
export const localEnabled = process.env.NEXT_PUBLIC_ENABLE_LOCAL === "true";
export const ANVIL_ACCOUNTS: readonly Address[] = [
  "0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266",
  "0x70997970C51812dc3A010C7d01b50e0d17dc79C8",
];

const wallets = connectorsForWallets(
  [{ groupName: "Wallets", wallets: [coreWallet, rabbyWallet, metaMaskWallet, injectedWallet, walletConnectWallet] }],
  {
    appName: "Vaultline",
    // Only WalletConnect (mobile QR) needs a real id; injected wallets work without one.
    projectId: process.env.NEXT_PUBLIC_WC_PROJECT_ID || "00000000000000000000000000000000",
  },
);

export const config = createConfig({
  chains: localEnabled ? [avalancheFuji, foundry] : [avalancheFuji],
  connectors: [...wallets, ...(localEnabled ? ANVIL_ACCOUNTS.map((a) => mock({ accounts: [a] })) : [])],
  transports: {
    [avalancheFuji.id]: http(process.env.NEXT_PUBLIC_FUJI_RPC_URL || "https://api.avax-test.network/ext/bc/C/rpc"),
    [foundry.id]: http("http://127.0.0.1:8545"),
  },
  ssr: true,
});

export type Deployment = {
  chainId: number;
  deployer: Address;
  tl: Address;
  gold: Address;
  fund: Address;
  goldOracle: Address;
  navOracle: Address;
  usdTryOracle: Address;
  avaxTryOracle: Address;
  wavax: Address;
  avaxUsdFeed: Address;
  pool: Address;
  deployTxs?: Record<string, { contract: string; hash: string }>;
};

export function getDeployment(chainId: number): Deployment | undefined {
  return (deployments as Record<string, Deployment | undefined>)[String(chainId)];
}

export function explorerUrl(chainId: number, kind: "tx" | "address", value: string) {
  return chainId === avalancheFuji.id ? `https://testnet.snowtrace.io/${kind}/${value}` : undefined;
}
