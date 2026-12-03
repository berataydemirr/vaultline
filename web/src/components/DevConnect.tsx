"use client";

import { useEffect, useState } from "react";
import { useAccount, useConnect, useDisconnect } from "wagmi";
import { foundry } from "wagmi/chains";
import { localEnabled } from "@/lib/chain";

/** Local development only (NEXT_PUBLIC_ENABLE_LOCAL=true): connect an unlocked anvil account in one click. */
export function DevConnect() {
  const { connect, connectors } = useConnect();
  const { disconnect } = useDisconnect();
  const { isConnected } = useAccount();
  const [mounted, setMounted] = useState(false);
  useEffect(() => setMounted(true), []);
  if (!localEnabled || !mounted) return null;
  const mocks = connectors.filter((c) => c.type === "mock");
  return (
    <div className="hidden items-center gap-1 md:flex">
      {isConnected ? (
        <button type="button" className="rounded-md border border-white/15 px-2 py-1 text-xs text-zinc-400" onClick={() => disconnect()}>
          dev: disconnect
        </button>
      ) : (
        mocks.map((c, i) => (
          <button
            key={c.uid}
            type="button"
            className="rounded-md border border-white/15 px-2 py-1 text-xs text-zinc-400 hover:text-white"
            onClick={() => connect({ connector: c, chainId: foundry.id })}
          >
            dev: anvil #{i}
          </button>
        ))
      )}
    </div>
  );
}
