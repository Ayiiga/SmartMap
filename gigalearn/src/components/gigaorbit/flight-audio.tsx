"use client";

import { useEffect, useRef } from "react";
import type { Mission } from "@/lib/gigaorbit/engine";

export function FlightAudio({ mission, active, muted, music }: {
  mission: Mission | null; active: boolean; muted: boolean; music: boolean;
}) {
  const score = useRef<HTMLAudioElement>(null);
  const cabin = useRef<HTMLAudioElement>(null);
  const engine = useRef<HTMLAudioElement>(null);
  const stage = mission?.stage;
  const thrust = stage === "launch" || stage === "transfer" || stage === "landing";
  const throttle = mission?.throttle ?? 0;

  useEffect(() => {
    const tracks = [
      { audio: score.current, enabled: active && music, volume: 0.19 },
      { audio: cabin.current, enabled: active && !muted, volume: stage === "eva" ? 0.20 : 0.10 },
      { audio: engine.current, enabled: active && !muted && thrust, volume: 0.14 },
    ];
    for (const { audio, enabled, volume } of tracks) {
      if (!audio) continue;
      audio.volume = volume;
      if (enabled) void audio.play().catch(() => {});
      else audio.pause();
    }
    return () => { for (const { audio } of tracks) audio?.pause(); };
  }, [active, music, muted, stage, thrust]);

  useEffect(() => {
    if (engine.current) engine.current.volume = 0.08 + 0.25 * throttle;
  }, [throttle, stage]);

  return <>
    <audio ref={score} src="/gigaorbit/flight-score.mp3" preload="auto" loop />
    <audio ref={cabin} src="/gigaorbit/flight-cabin.mp3" preload="auto" loop />
    <audio ref={engine} src="/gigaorbit/flight-engine.mp3" preload="auto" loop />
  </>;
}
