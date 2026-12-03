import { formatUnits, maxUint256 } from "viem";

const tryFmt = (digits: number) =>
  new Intl.NumberFormat("tr-TR", { style: "currency", currency: "TRY", maximumFractionDigits: digits, minimumFractionDigits: 0 });

/** A TL amount in token units (tTRY has 6 decimals) or WAD (18). */
export function fmtTRY(v: bigint | undefined, decimals = 6, digits = 0) {
  if (v === undefined) return "—";
  return tryFmt(digits).format(Number(formatUnits(v, decimals)));
}

/** An 8-decimal oracle price in TL. */
export function fmtPrice(v: bigint | undefined, decimals = 8) {
  if (v === undefined) return "—";
  const n = Number(formatUnits(v, decimals));
  return tryFmt(n < 10 ? 4 : 2).format(n);
}

export function fmtAmount(v: bigint | undefined, decimals = 18, digits = 2) {
  if (v === undefined) return "—";
  return new Intl.NumberFormat("en-US", { maximumFractionDigits: digits }).format(Number(formatUnits(v, decimals)));
}

export function fmtPct(wad: bigint | undefined, digits = 2) {
  if (wad === undefined) return "—";
  return `${(Number(formatUnits(wad, 18)) * 100).toFixed(digits)}%`;
}

export const bps = (b: number) => `${(b / 100).toFixed(0)}%`;

/** Health factor, WAD. No debt is reported on chain as max uint. */
export function fmtHF(hf: bigint | undefined) {
  if (hf === undefined) return "—";
  if (hf === maxUint256 || hf > 10n ** 24n) return "∞";
  return Number(formatUnits(hf, 18)).toFixed(3);
}

export function hfTone(hf: bigint | undefined) {
  if (hf === undefined || hf === maxUint256 || hf > 10n ** 24n) return "text-emerald-400";
  const n = Number(formatUnits(hf, 18));
  if (n < 1) return "text-red-400";
  if (n < 1.1) return "text-amber-400";
  return "text-emerald-400";
}

export const short = (a?: string) => (a ? `${a.slice(0, 6)}…${a.slice(-4)}` : "—");

export function ago(ts: bigint | number | undefined) {
  if (ts === undefined) return "—";
  const s = Math.max(0, Math.floor(Date.now() / 1000) - Number(ts));
  if (s < 60) return `${s}s ago`;
  if (s < 3600) return `${Math.floor(s / 60)} min ago`;
  if (s < 86400) return `${Math.floor(s / 3600)} h ago`;
  return `${Math.floor(s / 86400)} d ago`;
}
