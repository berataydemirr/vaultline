"use client";

import type { ReactNode } from "react";
import { useChainId } from "wagmi";
import { explorerUrl } from "@/lib/chain";
import { short } from "@/lib/format";

export function Card({ title, subtitle, children, right }: { title?: ReactNode; subtitle?: ReactNode; children: ReactNode; right?: ReactNode }) {
  return (
    <section className="rounded-2xl border border-white/10 bg-white/[0.03] p-5">
      {(title || right) && (
        <div className="mb-4 flex flex-wrap items-start justify-between gap-2">
          <div>
            {title && <h3 className="text-base font-semibold text-white">{title}</h3>}
            {subtitle && <p className="mt-1 text-sm text-zinc-400">{subtitle}</p>}
          </div>
          {right}
        </div>
      )}
      {children}
    </section>
  );
}

export function Button({
  children,
  onClick,
  disabled,
  tone = "primary",
  className = "",
}: {
  children: ReactNode;
  onClick?: () => void;
  disabled?: boolean;
  tone?: "primary" | "ghost" | "danger";
  className?: string;
}) {
  const tones = {
    primary: "bg-[#e84142] text-white hover:bg-[#d23738]",
    ghost: "border border-white/15 text-zinc-200 hover:bg-white/5",
    danger: "bg-red-600/80 text-white hover:bg-red-600",
  };
  return (
    <button
      type="button"
      onClick={onClick}
      disabled={disabled}
      className={`rounded-lg px-3.5 py-2 text-sm font-medium transition disabled:cursor-not-allowed disabled:opacity-40 ${tones[tone]} ${className}`}
    >
      {children}
    </button>
  );
}

export function AmountInput({
  value,
  onChange,
  suffix,
  onMax,
  maxLabel = "Max",
  placeholder = "0",
}: {
  value: string;
  onChange: (v: string) => void;
  suffix?: string;
  onMax?: () => void;
  maxLabel?: string;
  placeholder?: string;
}) {
  return (
    <div className="flex min-w-0 flex-1 items-center rounded-lg border border-white/15 bg-black/30 focus-within:border-white/40">
      <input
        inputMode="decimal"
        value={value}
        placeholder={placeholder}
        onChange={(e) => onChange(e.target.value.replace(",", ".").replace(/[^0-9.]/g, ""))}
        className="w-full min-w-0 bg-transparent px-3 py-2 text-sm tabular-nums text-white outline-none"
      />
      {onMax && (
        <button type="button" onClick={onMax} className="px-2 text-xs font-medium text-[#ff6b6c] hover:text-white">
          {maxLabel}
        </button>
      )}
      {suffix && <span className="pr-3 text-xs text-zinc-500">{suffix}</span>}
    </div>
  );
}

export function Stat({ label, value, hint, tone = "text-white" }: { label: string; value: ReactNode; hint?: ReactNode; tone?: string }) {
  return (
    <div className="min-w-0">
      <dt className="text-xs uppercase tracking-wide text-zinc-500">{label}</dt>
      <dd className={`mt-1 truncate text-lg font-semibold tabular-nums ${tone}`}>{value}</dd>
      {hint && <p className="mt-0.5 text-xs text-zinc-500">{hint}</p>}
    </div>
  );
}

export function AddressLink({ address, label }: { address: string; label?: string }) {
  const chainId = useChainId();
  const url = explorerUrl(chainId, "address", address);
  const text = label ?? short(address);
  return url ? (
    <a href={url} target="_blank" rel="noreferrer" className="font-mono text-xs text-zinc-300 underline decoration-white/20 hover:text-white">
      {text}
    </a>
  ) : (
    <span className="font-mono text-xs text-zinc-300">{text}</span>
  );
}

export function Notice({ tone = "info", children }: { tone?: "info" | "warn" | "error"; children: ReactNode }) {
  const tones = {
    info: "border-sky-500/25 bg-sky-500/5 text-sky-200",
    warn: "border-amber-500/30 bg-amber-500/5 text-amber-200",
    error: "border-red-500/30 bg-red-500/5 text-red-200",
  };
  return <div className={`rounded-xl border p-3 text-sm ${tones[tone]}`}>{children}</div>;
}
