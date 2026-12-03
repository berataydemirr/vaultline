"use client";

import { explorerUrl } from "@/lib/chain";
import { useTx } from "@/lib/tx";

/** Every transaction sent from this tab, with time to finality and a Snowtrace link. */
export function TxLog() {
  const { entries } = useTx();
  if (entries.length === 0) return null;
  return (
    <aside className="fixed inset-x-3 bottom-3 z-40 max-h-[40vh] overflow-y-auto rounded-2xl border border-white/10 bg-[#121218]/95 p-3 shadow-2xl backdrop-blur sm:left-auto sm:right-4 sm:bottom-4 sm:w-96">
      <h4 className="mb-2 text-xs font-semibold uppercase tracking-wide text-zinc-400">Transactions</h4>
      <ul className="space-y-2">
        {entries.map((e) => {
          const url = e.hash ? explorerUrl(e.chainId, "tx", e.hash) : undefined;
          return (
            <li key={e.id} className="rounded-lg bg-white/[0.04] p-2 text-sm">
              <div className="flex items-start justify-between gap-2">
                <span className="text-zinc-100">{e.label}</span>
                <span
                  className={`shrink-0 text-xs ${
                    e.status === "success" ? "text-emerald-400" : e.status === "error" ? "text-red-400" : "text-amber-300"
                  }`}
                >
                  {e.status === "pending" && "check + sign…"}
                  {e.status === "confirming" && "confirming…"}
                  {e.status === "success" && `final in ${(e.finalityMs! / 1000).toFixed(2)} s`}
                  {e.status === "error" && "failed"}
                </span>
              </div>
              {e.error && <p className="mt-1 break-words text-xs text-red-300">{e.error}</p>}
              {url && (
                <a href={url} target="_blank" rel="noreferrer" className="mt-1 block break-all font-mono text-xs text-zinc-400 underline decoration-white/20 hover:text-white">
                  {e.hash}
                </a>
              )}
            </li>
          );
        })}
      </ul>
    </aside>
  );
}
