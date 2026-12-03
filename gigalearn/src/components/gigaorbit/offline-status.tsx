"use client";

import { useEffect, useState } from "react";
import { ORBIT_RELEASE } from "@/lib/gigaorbit/offline-release";

type InstallPrompt = Event & { prompt: () => Promise<unknown> };

export function OfflineStatus() {
  const [status, setStatus] = useState<"preparing" | "ready" | "update" | "unavailable">("preparing");
  const [installPrompt, setInstallPrompt] = useState<InstallPrompt | null>(null);

  useEffect(() => {
    const offerInstall = (event: Event) => {
      event.preventDefault();
      setInstallPrompt(event as InstallPrompt);
    };
    const installed = () => setInstallPrompt(null);
    window.addEventListener("beforeinstallprompt", offerInstall);
    window.addEventListener("appinstalled", installed);
    return () => {
      window.removeEventListener("beforeinstallprompt", offerInstall);
      window.removeEventListener("appinstalled", installed);
    };
  }, []);

  useEffect(() => {
    const worker = navigator.serviceWorker;
    if (!worker || !("caches" in window)) {
      setStatus("unavailable");
      return;
    }
    let disposed = false;
    const check = async () => {
      if (!worker.controller) return;
      const cached = await caches.match("/", { ignoreSearch: true });
      const html = await cached?.text();
      if (!html || disposed) return;
      if (html.includes(`data-orbit-release="${ORBIT_RELEASE}"`)) {
        setStatus("ready");
      } else if (html.includes('data-orbit-release="')) {
        setStatus("update");
      }
    };
    const refresh = () => { void check().catch(() => { if (!disposed) setStatus("unavailable"); }); };
    const checkForUpdate = () => {
      if (!navigator.onLine || document.visibilityState !== "visible") return;
      void worker.getRegistration().then(async (registration) => {
        // Checking for updates never removes local progress or interrupts an active flight.
        if (!disposed && registration) await registration.update();
      }).catch(() => undefined);
    };
    const timeout = window.setTimeout(() => {
      if (!disposed) setStatus((current) => current === "preparing" ? "unavailable" : current);
    }, 45_000);
    refresh();
    worker.addEventListener("controllerchange", refresh);
    void worker.ready.then(() => {
      if (!disposed) {
        refresh();
        checkForUpdate();
      }
    });
    window.addEventListener("online", checkForUpdate);
    document.addEventListener("visibilitychange", checkForUpdate);
    return () => {
      disposed = true;
      window.clearTimeout(timeout);
      worker.removeEventListener("controllerchange", refresh);
      window.removeEventListener("online", checkForUpdate);
      document.removeEventListener("visibilitychange", checkForUpdate);
    };
  }, []);

  return (
    <div className="flex flex-wrap items-center gap-x-3 gap-y-2">
      <p role="status" className="text-xs font-semibold text-cyan-200">
        {status === "ready" ? "Ready to play offline" : status === "update" ? "Game update ready" :
          status === "preparing" ? "Preparing offline files…" : "Offline files aren’t ready. Open the game online to try again."}
      </p>
      {status === "update" && <button type="button" className="min-h-11 rounded-lg border border-cyan-300/50 px-3 text-xs font-bold" onClick={() => window.location.reload()}>Reload game</button>}
      {installPrompt && (
        <button type="button" className="min-h-11 rounded-lg border border-white/20 px-3 text-xs font-bold" onClick={() => {
          const prompt = installPrompt;
          setInstallPrompt(null);
          void prompt.prompt().catch(() => undefined);
        }}>Install GigaOrbit</button>
      )}
    </div>
  );
}
