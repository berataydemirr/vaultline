import type { NextConfig } from "next";

// Optional dependencies that wallet SDKs (WalletConnect, MetaMask SDK, Coinbase CDP) import but this app never uses.
const unusedOptional = [
  "@x402/core/client",
  "@x402/evm",
  "@x402/evm/exact/client",
  "@x402/evm/upto/client",
  "@x402/svm/exact/client",
  "@react-native-async-storage/async-storage",
  "pino-pretty",
  "lokijs",
  "encoding",
];

const nextConfig: NextConfig = {
  webpack: (config) => {
    config.resolve.alias = { ...config.resolve.alias, ...Object.fromEntries(unusedOptional.map((m) => [m, false])) };
    return config;
  },
};

export default nextConfig;
