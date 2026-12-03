import type { Address } from "viem";
import type { Deployment } from "./chain";

export type AssetKey = "gold" | "fund" | "wavax";

export type Asset = {
  key: AssetKey;
  address: Address;
  symbol: string;
  name: string;
  unit: string;
  decimals: number;
  /** How a customer gets it on testnet. */
  source: "onboard" | "wrap";
  blurb: string;
};

/** The three household savings the pool accepts, in the order the customer sees them. */
export function assetsOf(d: Deployment): Asset[] {
  return [
    {
      key: "gold",
      address: d.gold,
      symbol: "tGOLD",
      name: "Digital gold",
      unit: "g",
      decimals: 18,
      source: "onboard",
      blurb: "1 token = 1 gram held by the custodian. Stand-in for Takasbank BiGA.",
    },
    {
      key: "fund",
      address: d.fund,
      symbol: "tPPF",
      name: "Money-market fund",
      unit: "shares",
      decimals: 18,
      source: "onboard",
      blurb: "Para piyasası fonu shares, priced at NAV. Barely moves, so it lends the most.",
    },
    {
      key: "wavax",
      address: d.wavax,
      symbol: "WAVAX",
      name: "AVAX",
      unit: "AVAX",
      decimals: 18,
      source: "wrap",
      blurb: "Priced by the live Chainlink AVAX/USD feed × USD/TRY.",
    },
  ];
}

/** Minimal WAVAX ABI (the Fuji WAVAX is the canonical WETH9-style contract). */
export const wavaxAbi = [
  { type: "function", name: "deposit", inputs: [], outputs: [], stateMutability: "payable" },
  { type: "function", name: "withdraw", inputs: [{ name: "wad", type: "uint256" }], outputs: [], stateMutability: "nonpayable" },
  { type: "function", name: "balanceOf", inputs: [{ name: "", type: "address" }], outputs: [{ name: "", type: "uint256" }], stateMutability: "view" },
  { type: "function", name: "allowance", inputs: [{ name: "", type: "address" }, { name: "", type: "address" }], outputs: [{ name: "", type: "uint256" }], stateMutability: "view" },
  { type: "function", name: "approve", inputs: [{ name: "guy", type: "address" }, { name: "wad", type: "uint256" }], outputs: [{ name: "", type: "bool" }], stateMutability: "nonpayable" },
] as const;

/** Chainlink aggregator read, shared by the real AVAX/USD feed and our oracles. */
export const aggregatorAbi = [
  { type: "function", name: "description", inputs: [], outputs: [{ name: "", type: "string" }], stateMutability: "view" },
  { type: "function", name: "decimals", inputs: [], outputs: [{ name: "", type: "uint8" }], stateMutability: "view" },
  {
    type: "function",
    name: "latestRoundData",
    inputs: [],
    outputs: [
      { name: "roundId", type: "uint80" },
      { name: "answer", type: "int256" },
      { name: "startedAt", type: "uint256" },
      { name: "updatedAt", type: "uint256" },
      { name: "answeredInRound", type: "uint80" },
    ],
    stateMutability: "view",
  },
] as const;
