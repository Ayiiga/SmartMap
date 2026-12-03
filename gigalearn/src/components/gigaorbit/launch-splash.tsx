"use client";

import { Rocket } from "lucide-react";
import styles from "./launch-splash.module.css";

export function LaunchSplash({ onSkip }: { onSkip: () => void }) {
  return (
    <div className="absolute inset-0 z-30 grid place-items-center bg-[#030919] text-center">
      <div>
        <div className={styles.scene} aria-hidden="true">
          <span className={styles.planet} />
          <span className={styles.track} />
          <span className={styles.orbit}>
            <Rocket className={styles.rocket} size={39} fill="#b8e5ff" stroke="#08284e" />
          </span>
        </div>
        <p className="text-4xl font-black tracking-tight text-white sm:text-6xl">GigaOrbit</p>
        <button type="button" onClick={onSkip} className="mt-5 min-h-11 rounded-lg px-4 text-sm font-semibold text-cyan-200 hover:bg-white/10">Skip intro</button>
      </div>
    </div>
  );
}
