"use client";

import dynamic from "next/dynamic";
import Image from "next/image";
import { useCallback, useEffect, useRef, useState } from "react";
import {
  advance, action, award, canChoose, canInteract, destinations, interact,
  newProgress, restoreMission, restoreProgress, SAMPLE_POINTS, sampleDistance, STAGE_ALTITUDE_KM, ORBIT_ALTITUDE_KM,
  type ControlInput, type Destination, type HandlingMode, type Mission, type PilotProgress,
} from "@/lib/gigaorbit/engine";
import {
  AWARDS, STORE, buyItem, claimAward, itemPrice, preparedMission,
  recordCrash, recordSuccess, applyConsumable, equipRocket, prepareTrial, recordTrial, type ShopItem,
} from "@/lib/gigaorbit/economy";
import { FLEET, rocketFor, type RocketId } from "@/lib/gigaorbit/fleet";
import { FLIGHT_TRIALS, missionDay, type Trial } from "@/lib/gigaorbit/trials";
import { ORBIT_RELEASE } from "@/lib/gigaorbit/offline-release";
import { LaunchSplash } from "./launch-splash";
import { OfflineStatus } from "./offline-status";
import { requestFlightLandscape } from "./flight-orientation";
import flightLayout from "./flight-layout.module.css";

const Scene = dynamic(() => import("./scene").then((mod) => mod.GigaOrbitScene), {
  ssr: false,
  loading: () => <div className="grid h-full place-items-center text-sm font-semibold text-cyan-200">Preparing 3D spacecraft…</div>,
});
const FleetPreview = dynamic(() => import("./scene").then((mod) => mod.FleetPreview), {
  ssr: false,
  loading: () => <div className="grid h-full place-items-center text-sm text-slate-300">Loading spacecraft preview…</div>,
});
type View = "menu" | "game" | "map" | "help" | "settings" | "workshop" | "awards" | "trials";
type MoveAxis = { x: number; y: number };
const PROGRESS_KEY = "gigaorbit_web_pilot_v1";
const MISSION_KEY = "gigaorbit_web_mission_v1";
const CORE_FLEET = FLEET.filter((rocket) => !("airframe" in rocket));
const ADVANCED_FLEET = FLEET.filter((rocket) => "airframe" in rocket);
const NO_INPUT: ControlInput = { x: 0, y: 0, boost: false, brake: false, throttleDelta: 0, jump: false };

function Joystick({ onChange, sideways }: { onChange: (value: MoveAxis) => void; sideways: boolean }) {
  const pointerId = useRef<number | null>(null);
  const [stick, setStick] = useState<MoveAxis>({ x: 0, y: 0 });
  const move = (event: React.PointerEvent<HTMLDivElement>) => {
    if (pointerId.current !== event.pointerId) return;
    const r = event.currentTarget.getBoundingClientRect();
    const radius = Math.max(1, Math.min(r.width, r.height) * 0.35);
    const horizontal = (event.clientX - (r.left + r.width / 2)) / radius;
    const vertical = (event.clientY - (r.top + r.height / 2)) / radius;
    let x = sideways ? vertical : horizontal;
    let y = sideways ? -horizontal : vertical;
    const length = Math.max(1, Math.hypot(x, y));
    x /= length; y /= length;
    if (Math.hypot(x, y) < 0.12) { x = 0; y = 0; }
    setStick({ x, y }); onChange({ x, y });
  };
  const release = (event: React.PointerEvent<HTMLDivElement>) => {
    if (pointerId.current !== event.pointerId) return;
    pointerId.current = null; setStick({ x: 0, y: 0 }); onChange({ x: 0, y: 0 });
    try { event.currentTarget.releasePointerCapture(event.pointerId); } catch { /* already released */ }
  };
  return (
    <div
      role="group"
      aria-label="Flight and astronaut joystick. Drag to move; keyboard arrow keys also work."
      className={`relative size-[112px] select-none rounded-full border-[3px] border-cyan-200/65 bg-slate-950/70 shadow-[0_0_26px_rgba(67,218,252,.24)] sm:size-[142px] ${flightLayout.joystick}`}
      style={{ touchAction: "none" }}
      onPointerDown={(event) => { event.preventDefault(); pointerId.current = event.pointerId; event.currentTarget.setPointerCapture(event.pointerId); move(event); }}
      onPointerMove={move} onPointerUp={release} onPointerCancel={release}
    >
      <div className="absolute inset-[16%] rounded-full border border-cyan-300/25" />
      <div className={`absolute left-1/2 top-1/2 size-[46px] rounded-full border border-white/70 bg-gradient-to-br from-slate-200 to-cyan-500 shadow-xl sm:size-[60px] ${flightLayout.stick}`} style={{ transform: `translate(calc(-50% + ${stick.x * 32}px), calc(-50% + ${stick.y * 32}px))` }} />
      <span className="pointer-events-none absolute -bottom-6 inset-x-0 text-center text-[10px] font-semibold uppercase tracking-widest text-cyan-100">Move / steer</span>
    </div>
  );
}

function HoldButton({ label, onStart, onEnd, disabled = false, color = "cyan" }: {
  label: string; onStart: () => void; onEnd: () => void; disabled?: boolean; color?: "cyan" | "orange" | "gray";
}) {
  const colorClass = color === "orange" ? "border-orange-300/70 bg-orange-400/25 text-orange-50" : color === "gray" ? "border-white/30 bg-slate-900/80 text-white" : "border-cyan-200/70 bg-cyan-300/25 text-cyan-50";
  return (
    <button type="button" disabled={disabled}
      className={`min-h-11 min-w-[70px] select-none rounded-xl border px-3 py-2 text-xs font-black shadow-lg active:scale-[0.97] disabled:cursor-not-allowed disabled:opacity-40 sm:text-sm ${colorClass}`}
      style={{ touchAction: "none" }}
      onPointerDown={(e) => { e.preventDefault(); e.currentTarget.setPointerCapture(e.pointerId); onStart(); }}
      onPointerUp={onEnd} onPointerCancel={onEnd} onPointerLeave={onEnd}
      onKeyDown={(e) => { if (e.key === " " || e.key === "Enter") onStart(); }}
      onKeyUp={onEnd}
    >{label}</button>
  );
}

function PrimaryButton({ children, onClick, disabled = false, outline = false }: {
  children: React.ReactNode; onClick: () => void; disabled?: boolean; outline?: boolean;
}) {
  return <button type="button" disabled={disabled} onClick={onClick} className={`min-h-[48px] rounded-xl px-5 py-3 text-sm font-extrabold transition active:scale-[.98] disabled:cursor-not-allowed disabled:opacity-45 ${outline ? "border border-white/30 bg-slate-950/70 text-white hover:bg-white/10" : "bg-gradient-to-r from-cyan-300 to-blue-500 text-[#06162c] shadow-[0_10px_38px_rgba(45,212,255,.22)] hover:brightness-110"}`}>{children}</button>;
}

function stageName(stage: Mission["stage"]): string {
  return ({ launch: "ROCKET LAUNCH", orbit: "EARTH ORBIT", transfer: "INTERPLANETARY TRANSFER", landing: "PLANETARY LANDING", eva: "SURFACE EXPEDITION", complete: "MISSION COMPLETED", failed: "MISSION RECOVERY" })[stage];
}
function objective(mission: Mission): string {
  if (mission.stage === "launch") {
    if (mission.staged) return `Reach ${ORBIT_ALTITUDE_KM} km and establish orbit.`;
    return mission.altitudeKm >= STAGE_ALTITUDE_KM ? "Separate the first stage now." : `Reach ${STAGE_ALTITUDE_KM} km to separate the first stage.`;
  }
  if (mission.stage === "orbit") return "Orbit achieved! Begin the next transfer.";
  if (mission.stage === "transfer") return `Pilot toward ${mission.destination === "moon" ? "the Moon" : "Mars"} and complete the transfer burn.`;
  if (mission.stage === "landing") return mission.trial?.id === "touchdown"
    ? "Deploy gear · slow to 4.5 m/s · land within 6 m."
    : "Deploy landing gear · brake below 7 m/s · land in the zone.";
  if (mission.stage === "eva") return mission.samples === SAMPLE_POINTS[mission.destination].length ? "Return to the spacecraft and deliver the samples." : "Walk toward the blue sample and collect it.";
  return mission.message;
}

export default function GigaOrbitGame() {
  const [view, setView] = useState<View>("menu");
  const [mission, setMission] = useState<Mission | null>(null);
  const [progress, setProgress] = useState<PilotProgress>(newProgress);
  const [savedMission, setSavedMission] = useState<Mission | null>(null);
  const [paused, setPaused] = useState(false);
  const [ready, setReady] = useState(false);
  const [showIntro, setShowIntro] = useState(true);
  const [boardDay, setBoardDay] = useState(0);
  const [trialCoins, setTrialCoins] = useState(0);
  const [message, setMessage] = useState<string | null>(null);
  const [selectedDestination, setSelectedDestination] = useState<Destination>("moon");
  const [mute, setMute] = useState(false);
  const playCue = useCallback((frequency: number) => {
    if (mute) return;
    try {
      const ctx = new window.AudioContext();
      const oscillator = ctx.createOscillator();
      const gain = ctx.createGain();
      oscillator.type = "sine";
      oscillator.frequency.setValueAtTime(frequency, ctx.currentTime);
      oscillator.frequency.exponentialRampToValueAtTime(frequency * 1.25, ctx.currentTime + 0.16);
      gain.gain.setValueAtTime(0.0001, ctx.currentTime);
      gain.gain.exponentialRampToValueAtTime(0.07, ctx.currentTime + 0.02);
      gain.gain.exponentialRampToValueAtTime(0.0001, ctx.currentTime + 0.23);
      oscillator.connect(gain); gain.connect(ctx.destination);
      oscillator.start(); oscillator.stop(ctx.currentTime + 0.24);
      oscillator.onended = () => { void ctx.close(); };
    } catch { /* Browser without Web Audio continues silently */ }
  }, [mute]);
  const [inspectedRocket, setInspectedRocket] = useState<RocketId | null>(null);
  const [portrait, setPortrait] = useState(false);
  const gameRoot = useRef<HTMLElement>(null);
  const releaseLandscape = useRef<(() => void) | null>(null);
  const motionRef = useRef<ControlInput>({ ...NO_INPUT });
  const missionRef = useRef<Mission | null>(null);
  const progressRef = useRef<PilotProgress>(newProgress());
  const pausedRef = useRef(false);
  const lastFrame = useRef(0);
  const lastPaint = useRef(0);
  const viewRef = useRef<View>("menu");

  const syncMission = useCallback((next: Mission | null) => {
    missionRef.current = next; setMission(next);
  }, []);
  const syncView = useCallback((next: View) => {
    if (next === "game" && viewRef.current !== "game" && gameRoot.current) {
      releaseLandscape.current = requestFlightLandscape(gameRoot.current);
    } else if (next !== "game") {
      releaseLandscape.current?.();
      releaseLandscape.current = null;
    }
    viewRef.current = next;
    setView(next);
  }, []);

  useEffect(() => () => releaseLandscape.current?.(), []);
  const syncProgress = useCallback((next: PilotProgress) => {
    progressRef.current = next; setProgress(next);
    try { window.localStorage.setItem(PROGRESS_KEY, JSON.stringify(next)); }
    catch { /* Local storage is optional */ }
  }, []);
  const clearCheckpoint = useCallback(() => {
    setSavedMission(null);
    try { window.localStorage.removeItem(MISSION_KEY); } catch { /* Storage may be restricted */ }
  }, []);
  const finishFlight = useCallback((next: Mission) => {
    clearCheckpoint();
    const current = progressRef.current;
    if (next.trial) {
      const result = recordTrial(current, next);
      setTrialCoins(result.coins);
      syncProgress(result.progress);
      return;
    }
    next.awarded = !current.completed.includes(next.destination);
    syncProgress(recordSuccess(award(current, next), next));
  }, [clearCheckpoint, syncProgress]);
  const syncPaused = useCallback((next: boolean) => { pausedRef.current = next; setPaused(next); }, []);

  useEffect(() => {
    const intro = window.setTimeout(() => setShowIntro(false), 1750);
    return () => window.clearTimeout(intro);
  }, []);

  useEffect(() => {
    if (typeof window.matchMedia !== "function") return;
    const orientation = window.matchMedia("(orientation: portrait)");
    const update = () => {
      motionRef.current = { ...NO_INPUT };
      setPortrait(orientation.matches);
    };
    update();
    orientation.addEventListener("change", update);
    return () => orientation.removeEventListener("change", update);
  }, []);

  useEffect(() => {
    try {
      const p = restoreProgress(window.localStorage.getItem(PROGRESS_KEY));
      const m = restoreMission(window.localStorage.getItem(MISSION_KEY));
      syncProgress(p);
      setSelectedDestination(m?.destination ?? "moon");
      setSavedMission(m);
      syncMission(m);
    } catch { /* Restricted storage still permits guest play */ }
    setReady(true);
  }, [syncProgress, syncMission]);

  useEffect(() => {
    if (!ready) return;
    const persist = () => {
      try {
        window.localStorage.setItem(PROGRESS_KEY, JSON.stringify(progressRef.current));
        const m = missionRef.current;
        if (m && !["complete", "failed"].includes(m.stage)) {
          window.localStorage.setItem(MISSION_KEY, JSON.stringify(m));
        } else if (!m || ["complete", "failed"].includes(m.stage)) {
          window.localStorage.removeItem(MISSION_KEY);
        }
      } catch { /* Play remains available if storage is unavailable */ }
    };
    const timer = window.setInterval(persist, 1800);
    window.addEventListener("pagehide", persist);
    return () => { window.clearInterval(timer); window.removeEventListener("pagehide", persist); persist(); };
  }, [ready]);

  useEffect(() => {
    if (!ready) return;
    let raf = 0;
    const tick = (now: number) => {
      const dt = lastFrame.current ? Math.min(0.065, (now - lastFrame.current) / 1000) : 0;
      lastFrame.current = now;
      const old = missionRef.current;
      if (dt > 0 && viewRef.current === "game" && !pausedRef.current && old && !["complete", "failed"].includes(old.stage)) {
        const next = advance(old, motionRef.current, dt);
        if (old.stage !== next.stage) {
          motionRef.current = { ...NO_INPUT };
          if (next.stage === "orbit") syncProgress(claimAward(progressRef.current, "first_orbit"));
          if (next.stage === "eva") {
            syncProgress(claimAward(progressRef.current, next.destination === "moon" ? "moon_landed" : "mars_landed"));
          }
          if (next.stage === "failed") {
            clearCheckpoint();
            if (!next.trial) {
              const damagedHull = recordCrash(progressRef.current);
              next.hull = damagedHull.hull;
              syncProgress(damagedHull);
            }
          }
          if (next.stage === "complete") finishFlight(next);
          setMessage(next.message);
        }
        missionRef.current = next;
        if (now - lastPaint.current > 85 || old.stage !== next.stage) {
          setMission({ ...next }); lastPaint.current = now;
        }
      }
      raf = window.requestAnimationFrame(tick);
    };
    raf = window.requestAnimationFrame(tick);
    return () => { window.cancelAnimationFrame(raf); lastFrame.current = 0; };
  }, [ready, syncProgress, clearCheckpoint, finishFlight]);

  useEffect(() => {
    if (view !== "game" || paused) return;
    const down = (e: KeyboardEvent) => {
      const key = e.key.toLowerCase();
      if (["arrowup", "arrowdown", "arrowleft", "arrowright", " "].includes(key)) e.preventDefault();
      if (key === "arrowleft" || key === "a") motionRef.current.x = -1;
      if (key === "arrowright" || key === "d") motionRef.current.x = 1;
      if (key === "arrowup" || key === "w") motionRef.current.y = -1;
      if (key === "arrowdown" || key === "s") motionRef.current.y = 1;
      if (key === " " && missionRef.current?.stage === "eva") motionRef.current.jump = true;
      else if (key === " " || key === "b") motionRef.current.brake = true;
      if (key === "shift") motionRef.current.boost = true;
      if (key === "=" || key === "+") motionRef.current.throttleDelta = 1;
      if (key === "-" || key === "_") motionRef.current.throttleDelta = -1;
      if (key === "e") performInteract();
      if (key === "g") performAction("gear");
      if (key === "t") performAction("stage");
      if (key === "escape") syncPaused(true);
    };
    const up = (e: KeyboardEvent) => {
      const key = e.key.toLowerCase();
      if (["arrowleft", "arrowright", "a", "d"].includes(key)) motionRef.current.x = 0;
      if (["arrowup", "arrowdown", "w", "s"].includes(key)) motionRef.current.y = 0;
      if (key === " ") motionRef.current.jump = false;
      if (key === " " || key === "b") motionRef.current.brake = false;
      if (key === "shift") motionRef.current.boost = false;
      if (["=", "+", "-", "_"].includes(key)) motionRef.current.throttleDelta = 0;
    };
    window.addEventListener("keydown", down); window.addEventListener("keyup", up);
    return () => { window.removeEventListener("keydown", down); window.removeEventListener("keyup", up); motionRef.current = { ...NO_INPUT }; };
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [view, paused]);

  const start = (destination: Destination, trial?: Trial) => {
    if (!canChoose(destination, progressRef.current)) { setMessage("Finish your Moon mission first to unlock Mars."); return; }
    setSelectedDestination(destination);
    syncMission(trial ? prepareTrial(trial, progressRef.current) : preparedMission(destination, progressRef.current));
    setTrialCoins(0);
    setSavedMission(null);
    syncPaused(false); syncView("game"); setMessage(null); playCue(440);
  };
  const continueSaved = () => {
    if (!savedMission) return;
    syncMission(savedMission); syncPaused(false); syncView("game"); setMessage("Your locally saved flight has resumed.");
  };
  const backToMenu = () => {
    if (missionRef.current && !["complete", "failed"].includes(missionRef.current.stage)) {
      const snapshot = { ...missionRef.current };
      setSavedMission(snapshot);
      try { window.localStorage.setItem(MISSION_KEY, JSON.stringify(snapshot)); } catch { /* Private browsing */ }
    }
    syncPaused(false); syncView("menu"); setMessage(null); motionRef.current = { ...NO_INPUT };
  };
  const performAction = (name: "stage" | "transfer" | "gear" | "retry" | "eva") => {
    const m = missionRef.current;
    if (!m) return;
    const next = action(m, name);
    if (next !== m) { syncMission(next); setMessage(next.message); playCue(name === "stage" ? 660 : 520); }
  };
  const performInteract = () => {
    const m = missionRef.current;
    if (!m) return;
    const next = interact(m);
    if (next.stage === "complete" && m.stage !== "complete") finishFlight(next);
    syncMission(next); setMessage(next.message);
    if (next.samples > m.samples || next.stage === "complete") playCue(740);
  };
  const changeMode = (mode: HandlingMode) => {
    const next = { ...progressRef.current, mode };
    syncProgress(next);
    setMessage(`${mode === "explorer" ? "Explorer" : "Pilot"} handling selected for new missions.`);
  };
  const resetForNewMission = () => {
    const m = missionRef.current;
    start(m?.destination ?? selectedDestination, m?.trial);
  };
  const openTrials = () => { setBoardDay(missionDay()); setMessage(null); syncView("trials"); };
  const purchase = (item: ShopItem) => {
    const result = buyItem(progressRef.current, item);
    if (result.ok) { syncProgress(result.progress); playCue(610); }
    setMessage(result.message);
  };
  const activateKit = (item: "fuelCell" | "repairKit") => {
    const activeMission = viewRef.current === "game" ? missionRef.current : null;
    const result = applyConsumable(progressRef.current, activeMission, item);
    if (result.ok) {
      syncProgress(result.progress);
      if (result.mission) syncMission(result.mission);
      else if (item === "repairKit" && savedMission) {
        const fixed = { ...savedMission, hull: Math.min(savedMission.maxHull, savedMission.hull + 35) };
        setSavedMission(fixed); syncMission(fixed);
        try { window.localStorage.setItem(MISSION_KEY, JSON.stringify(fixed)); } catch { /* Play continues */ }
      }
      playCue(720);
    }
    setMessage(result.message);
  };
  const openWorkshopFromFlight = () => {
    const current = missionRef.current;
    if (current && !["complete", "failed"].includes(current.stage)) {
      const snapshot = { ...current };
      setSavedMission(snapshot);
      try { window.localStorage.setItem(MISSION_KEY, JSON.stringify(snapshot)); } catch { /* Optional saving */ }
    }
    syncPaused(false); syncView("workshop");
  };
  const craftInWorkshop = rocketFor(inspectedRocket ?? progress.equippedRocket);
  const advancedFleet = "airframe" in craftInWorkshop;
  const coinShortfall = progress.ownedRockets.includes(craftInWorkshop.id) ? 0 : Math.max(0, craftInWorkshop.price - progress.credits);
  const isLaunch = mission?.stage === "launch";
  const atmosphere = isLaunch ? Math.max(0, 1 - mission.altitudeKm / 55) : 0;

  return (
    <main ref={gameRoot} data-orbit-release={ORBIT_RELEASE} className="relative h-[100dvh] w-full overflow-hidden bg-[#020715] text-white" style={{ touchAction: "pan-y" }}>
      {view !== "game" && <>
        <div aria-hidden className="pointer-events-none absolute inset-0 bg-[url('/gigaorbit/earth-orbit.webp')] bg-cover bg-[center_65%] opacity-45" />
        <div aria-hidden className="pointer-events-none absolute inset-0 bg-gradient-to-t from-[#020617] via-[#030717]/55 to-[#040719]/70" />
      </>}

      {view !== "game" && (
        <div inert={showIntro} className="relative z-10 flex h-full flex-col">
          <header className="flex items-center justify-between gap-3 border-b border-white/10 bg-[#030a20]/65 px-3 py-2.5 backdrop-blur-md sm:px-7" style={{ paddingTop: "max(.6rem, env(safe-area-inset-top))" }}>
            <div className="flex items-center gap-2.5">
              <Image unoptimized src="/gigaorbit/mission-control-icon-192.png" alt="GigaOrbit logo" width={48} height={48} className="size-10 rounded-xl border border-cyan-300/40 object-cover sm:size-12" priority />
              <div><p className="text-base font-black leading-none tracking-tight sm:text-xl">GigaOrbit</p><p className="mt-1 text-[9px] font-bold uppercase tracking-[.24em] text-cyan-300">Beyond Earth · Giga3 AI</p></div>
            </div>
            <a href="/map" className="rounded-lg border border-white/25 bg-[#07132b]/60 px-3 py-2 text-xs font-bold hover:bg-white/10">Smart Map ↗</a>
          </header>
          <div className="min-h-0 flex-1 overflow-y-auto overscroll-contain px-4 pb-7 pt-6 sm:px-9">
            <div className="mx-auto max-w-6xl">
              {view === "menu" && (
                <div className="grid gap-6 lg:grid-cols-[1fr_340px] lg:items-center">
                  <section className="space-y-4 pt-2 sm:space-y-6 sm:pt-10">
                    <OfflineStatus />
                    <h1 className="max-w-3xl text-5xl font-black tracking-[-.045em] text-white drop-shadow-xl sm:text-7xl">Giga<span className="bg-gradient-to-r from-cyan-300 to-violet-400 bg-clip-text text-transparent">Orbit</span><span className="block text-[.50em] font-bold tracking-normal">Beyond Earth</span></h1>
                    <p className="text-lg font-extrabold text-cyan-200">Mission Control</p>
                    <p className="max-w-lg text-sm leading-7 text-slate-200 sm:text-base">Launch from Earth, fly to the Moon and Mars, and head out on foot to collect samples. Take on shorter flight trials to hone your skills and beat your records.</p>
                    <div className="flex flex-wrap gap-3">
                      <PrimaryButton onClick={() => start("moon")}>🚀 START EARTH → MOON</PrimaryButton>
                      {savedMission && <PrimaryButton outline onClick={continueSaved}>▶ CONTINUE SAVED FLIGHT</PrimaryButton>}
                      <PrimaryButton outline onClick={openTrials}>DAILY FLIGHT TRIALS</PrimaryButton>
                    </div>
                    <p className="text-sm font-semibold text-cyan-100">Equipped: {rocketFor(progress.equippedRocket).name}</p>
                    <p className="text-xs text-slate-300">No login or real-money payment. Earn virtual coins, collect awards, buy fuel and repair equipment. Saves stay on this device.</p>
                  </section>
                  <section className="rounded-2xl border border-cyan-300/35 bg-[#060e28]/85 p-4 shadow-[0_8px_42px_rgba(0,0,0,.4)] backdrop-blur-xl sm:p-6">
                    <p className="text-xs font-extrabold uppercase tracking-[.2em] text-cyan-300">Mission dashboard</p>
                    <div className="relative my-4 aspect-[2/1] overflow-hidden rounded-xl border border-white/15">
                      <Image unoptimized src="/gigaorbit/launch-rocket.webp" alt="A rocket lifting off from Earth" fill className="object-cover object-[center_46%]" />
                    </div>
                    <div className="grid grid-cols-3 gap-2 text-center">
                      <div className="rounded-lg bg-white/10 p-2"><p className="text-xl font-black text-cyan-200">{progress.credits}</p><p className="text-[10px]">🪙 Coins</p></div>
                      <div className="rounded-lg bg-white/10 p-2"><p className="text-xl font-black text-cyan-200">{progress.xp}</p><p className="text-[10px]">XP</p></div>
                      <div className="rounded-lg bg-white/10 p-2"><p className="text-xl font-black text-cyan-200">{progress.completed.length}/2</p><p className="text-[10px]">Missions</p></div>
                    </div>
                    <div className="mt-4 grid grid-cols-2 gap-2">
                      <PrimaryButton outline onClick={() => syncView("workshop")}>🛠️ ROCKET WORKSHOP</PrimaryButton>
                      <PrimaryButton outline onClick={() => syncView("awards")}>🏆 AWARDS & PRIZES</PrimaryButton>
                      <PrimaryButton outline onClick={() => syncView("map")}>🪐 DESTINATIONS</PrimaryButton>
                      <PrimaryButton outline onClick={() => syncView("help")}>🎮 HOW TO PLAY</PrimaryButton>
                      <PrimaryButton outline onClick={() => syncView("settings")}>⚙ SETTINGS</PrimaryButton>
                      <PrimaryButton outline onClick={() => start("mars")} disabled={!canChoose("mars", progress)}>🔴 MARS</PrimaryButton>
                    </div>
                    {!canChoose("mars", progress) && <p className="mt-3 text-xs text-amber-200">🔒 Complete the Moon mission to unlock Mars.</p>}
                  </section>
                </div>
              )}
              {view === "trials" && (
                <section aria-label="Daily flight trials" className="mx-auto max-w-5xl rounded-2xl border border-cyan-300/35 bg-[#07142e]/95 p-4 sm:p-8">
                  <div className="flex flex-wrap items-center justify-between gap-3">
                    <h1 className="text-3xl font-black">Daily flight trials</h1>
                    <PrimaryButton outline onClick={backToMenu}>← BACK</PrimaryButton>
                  </div>
                  <p className="mt-2 text-sm text-slate-200">Fly three short missions. A successful run earns coins once per trial each UTC day. Replay anytime to improve your best time.</p>
                  {savedMission && <div className="mt-4 flex flex-wrap items-center gap-3">
                    <p className="text-sm text-cyan-100">Resume your saved flight before starting another.</p>
                    <PrimaryButton outline onClick={continueSaved}>CONTINUE SAVED FLIGHT</PrimaryButton>
                  </div>}
                  <div className="mt-5 grid gap-3 sm:grid-cols-3">
                    {FLIGHT_TRIALS.map((trial) => {
                      const record = progress.trialRecords[trial.id];
                      const claimed = record && record.day >= boardDay;
                      return (
                        <article key={trial.id} className="flex flex-col rounded-xl border border-white/15 bg-[#0b1d37] p-4">
                          <h2 className="text-lg font-black">{trial.title}</h2>
                          <p className="mt-2 flex-1 text-sm text-slate-200">{trial.objective}</p>
                          <p className="mt-4 text-sm font-bold text-amber-300">{claimed ? "Today’s coins earned" : `+${trial.coins} coins`}</p>
                          <p className="mt-1 text-xs text-slate-200">{record ? `Best time: ${record.seconds.toFixed(1)} s` : "No recorded time"}</p>
                          <div className="mt-3"><PrimaryButton disabled={!!savedMission} onClick={() => start("moon", { id: trial.id, day: missionDay() })}>{claimed ? "FLY AGAIN" : "FLY TRIAL"}</PrimaryButton></div>
                        </article>
                      );
                    })}
                  </div>
                </section>
              )}
              {view === "map" && (
                <section>
                  <div className="mb-5 flex items-center justify-between gap-3"><h1 className="text-2xl font-black sm:text-4xl">Solar system missions</h1><PrimaryButton outline onClick={() => syncView("menu")}>← HOME</PrimaryButton></div>
                  <p className="mb-4 text-sm text-slate-200">Progressively unlock new worlds. Missions not built yet are clearly marked as planned.</p>
                  <div className="grid grid-cols-2 gap-3 sm:grid-cols-3 lg:grid-cols-4">
                    {destinations.map((d) => {
                      const unlocked = d.body === "earth" || d.body === "moon" || (d.body === "mars" && canChoose("mars", progress));
                      const playable = d.body === "moon" || d.body === "mars";
                      return <div key={d.body} className="rounded-xl border border-white/20 bg-slate-950/75 p-3">
                        <div className="mb-3 text-4xl">{({ earth: "🌍", moon: "🌕", mars: "🔴", venus: "🟠", mercury: "🌑", jupiter: "🪐", saturn: "🪐", uranus: "🔵", neptune: "🔵" } as Record<string,string>)[d.body]}</div>
                        <p className="text-lg font-black">{d.name}</p><p className="min-h-10 text-xs leading-5 text-slate-300">{d.status}</p>
                        {playable ? <button type="button" disabled={!unlocked} onClick={() => start(d.body as Destination)} className="mt-3 min-h-11 w-full rounded-lg bg-cyan-300 px-2 text-sm font-extrabold text-[#051328] disabled:bg-slate-700 disabled:text-slate-400">{unlocked ? "PLAY MISSION" : "🔒 LOCKED"}</button> : <p className="mt-3 rounded-lg border border-white/20 px-2 py-3 text-center text-xs text-slate-300">{d.body === "earth" ? "Launch from Earth" : "COMING LATER"}</p>}
                      </div>;
                    })}
                  </div>
                </section>
              )}
              {view === "help" && (
                <section className="mx-auto max-w-3xl rounded-2xl border border-cyan-300/30 bg-slate-950/85 p-5 sm:p-9">
                  <h1 className="text-3xl font-black">Pilot training academy</h1>
                  <div className="relative mt-4 h-36 overflow-hidden rounded-xl border border-white/20 sm:h-52">
                    <Image unoptimized src="/gigaorbit/astronaut-eva.webp" alt="Astronaut space expedition concept used as flight training artwork" fill sizes="(max-width: 640px) 100vw, 760px" className="object-cover object-center" />
                  </div>
                  <p className="mt-3 leading-7 text-slate-200">1. Tap START and steer with the left joystick. Hold THRUST + or THRUST − to change engine power. BOOST gives an extra push but uses fuel.</p>
                  <p className="mt-3 leading-7 text-slate-200">2. At 25 km, tap STAGE to separate the booster. Reach orbit and tap BEGIN TRANSFER.</p>
                  <p className="mt-3 leading-7 text-slate-200">3. During descent, deploy GEAR, use BRAKE to reduce speed, and steer toward the landing zone.</p>
                  <p className="mt-3 leading-7 text-slate-200">4. On the surface, drag the joystick to walk. Tap COLLECT near glowing samples, then return to the lander.</p>
                  <p className="mt-3 text-xs text-cyan-200">Keyboard: arrows / WASD to move, T stage, G landing gear, E interact, Space brake, Shift boost, Esc pause.</p>
                  <div className="mt-5 flex flex-wrap gap-3"><PrimaryButton onClick={() => start("moon")}>START TRAINING MISSION</PrimaryButton><PrimaryButton outline onClick={() => syncView("menu")}>BACK</PrimaryButton></div>
                </section>
              )}
              {view === "workshop" && (
                <section className="mx-auto max-w-4xl rounded-2xl border border-cyan-300/35 bg-[#07142e]/95 p-4 sm:p-8">
                  <div className="flex flex-wrap items-center justify-between gap-3">
                    <h1 className="text-2xl font-black sm:text-4xl">🛠️ Rocket workshop & store</h1>
                    <PrimaryButton outline onClick={() => syncView("menu")}>← BACK</PrimaryButton>
                  </div>
                  <p className="mt-2 text-base font-bold text-amber-300">🪙 {progress.credits} coins · Hull {progress.hull}/{100 + progress.upgrades.armor * 20}</p>
                  <section aria-label="Rocket fleet" className="mt-5">
                    <h2 className="text-xl font-black">Rocket fleet</h2>
                    <p className="mt-1 text-sm text-slate-300">Choose a vehicle for your next launch. Saved flights keep the rocket they started with.</p>
                    <div aria-label="Fleet tiers" className="mt-4 flex gap-2">
                      <button type="button" aria-pressed={!advancedFleet} onClick={() => { if (advancedFleet) setInspectedRocket(CORE_FLEET[0].id); }}
                        className="min-h-11 rounded-xl border border-white/20 px-3 text-sm font-bold aria-pressed:border-cyan-300 aria-pressed:bg-cyan-300/15">Core fleet</button>
                      <button type="button" aria-pressed={advancedFleet} onClick={() => { if (!advancedFleet) setInspectedRocket(ADVANCED_FLEET[0].id); }}
                        className="min-h-11 rounded-xl border border-amber-200/40 px-3 text-sm font-bold text-amber-100 aria-pressed:border-amber-200 aria-pressed:bg-amber-300/15">Advanced fleet</button>
                    </div>
                    <div className="mt-4 grid gap-4 md:grid-cols-[1fr_1fr]">
                      <div aria-label="Browse rocket designs" className="grid grid-cols-2 gap-2 self-start">
                        {(advancedFleet ? ADVANCED_FLEET : CORE_FLEET).map((rocket) => (
                          <button key={rocket.id} type="button" aria-pressed={craftInWorkshop.id === rocket.id} onClick={() => setInspectedRocket(rocket.id)}
                            className="rounded-xl border border-white/15 bg-slate-950/55 p-3 text-left hover:border-cyan-300 aria-pressed:border-cyan-300 aria-pressed:bg-cyan-300/10">
                            <span className="block text-sm font-extrabold">{rocket.name}</span>
                            <span className="mt-0.5 block text-xs text-slate-300">{rocket.type}</span>
                            <span className="mt-2 block text-xs font-semibold text-cyan-200">{progress.equippedRocket === rocket.id ? "Equipped" : progress.ownedRockets.includes(rocket.id) ? "Available" : `${rocket.price} coins`}</span>
                          </button>
                        ))}
                      </div>
                      <article className="overflow-hidden rounded-xl border border-white/15 bg-[#0b1628]">
                        <div className="h-56 bg-[radial-gradient(ellipse_at_center,#344c73,transparent_72%)]">
                          <FleetPreview rocketId={craftInWorkshop.id} />
                        </div>
                        <div className="px-4 pb-4">
                          <h3 className="text-lg font-extrabold">{craftInWorkshop.name}</h3>
                          <p className="mt-1 text-sm text-slate-300">{craftInWorkshop.description}</p>
                          <dl aria-label="In-game performance" className="mt-3 grid grid-cols-2 gap-2 rounded-lg bg-black/15 p-2 text-center text-xs sm:grid-cols-4">
                            <div><dt className="text-slate-300">Base fuel</dt><dd className="font-bold">{craftInWorkshop.fuel}</dd></div>
                            <div><dt className="text-slate-300">Launch thrust</dt><dd className="font-bold">{Math.round(craftInWorkshop.thrust * 100)}%</dd></div>
                            <div><dt className="text-slate-300">Fuel use</dt><dd className="font-bold">{Math.round(craftInWorkshop.burn * 100)}%</dd></div>
                            <div><dt className="text-slate-300">Steering</dt><dd className="font-bold">{Math.round(craftInWorkshop.agility * 100)}%</dd></div>
                          </dl>
                          <button type="button" disabled={progress.equippedRocket === craftInWorkshop.id || coinShortfall > 0}
                            onClick={() => {
                              const result = equipRocket(progressRef.current, craftInWorkshop.id);
                              if (result.ok) { syncProgress(result.progress); playCue(610); }
                              setMessage(result.message);
                            }}
                            className="mt-4 min-h-11 w-full rounded-lg bg-cyan-300 px-3 font-extrabold text-[#061328] disabled:opacity-55">
                            {progress.equippedRocket === craftInWorkshop.id ? "ROCKET EQUIPPED" : progress.ownedRockets.includes(craftInWorkshop.id) ? `EQUIP ${craftInWorkshop.name}` : `UNLOCK & EQUIP · ${craftInWorkshop.price} COINS`}
                          </button>
                          {coinShortfall > 0 && <p className="mt-2 text-sm text-amber-100">{coinShortfall.toLocaleString()} more coins needed. Earn coins from missions and daily trials.</p>}
                        </div>
                      </article>
                    </div>
                  </section>
                  {message && <p role="status" className="mt-4 rounded-lg bg-cyan-200/10 p-3 text-sm text-cyan-100">{message}</p>}
                  <h2 className="mt-7 text-xl font-black">Flight supplies & upgrades</h2>
                  <div className="mt-3 grid gap-3 sm:grid-cols-2">
                    {STORE.map(item => {
                      const price = itemPrice(item.id, progress);
                      const level = item.category === "upgrade" ? progress.upgrades[item.id as "tank" | "armor" | "suit"] : null;
                      return <article key={item.id} className="rounded-xl border border-white/15 bg-white/[.06] p-4">
                        <p className="text-lg font-extrabold">{item.icon} {item.name}</p>
                        <p className="mt-1 min-h-10 text-sm leading-5 text-slate-300">{item.description}</p>
                        <p className="mt-2 text-xs text-cyan-200">{level !== null ? `Upgrade level: ${level}/3` : `Owned: ${progress.inventory[item.id as "fuelCell" | "repairKit"]}`}</p>
                        <button type="button" disabled={level === 3 || progress.credits < price} onClick={() => purchase(item.id)} className="mt-3 min-h-11 w-full rounded-lg bg-cyan-300 px-3 font-extrabold text-[#061328] disabled:opacity-45">{level === 3 ? "MAX LEVEL" : `BUY · 🪙 ${price}`}</button>
                      </article>;
                    })}
                  </div>
                  <div className="mt-4 flex flex-wrap gap-3">
                    <PrimaryButton outline disabled={progress.inventory.repairKit <= 0 || progress.hull >= 100 + progress.upgrades.armor * 20} onClick={() => activateKit("repairKit")}>🛠️ USE REPAIR KIT ({progress.inventory.repairKit})</PrimaryButton>
                    {savedMission && <PrimaryButton outline onClick={continueSaved}>▶ CONTINUE SAVED FLIGHT</PrimaryButton>}
                    <PrimaryButton onClick={() => start("moon")}>🚀 START MOON MISSION</PrimaryButton>
                  </div>
                </section>
              )}
              {view === "awards" && (
                <section className="mx-auto max-w-3xl rounded-2xl border border-amber-300/35 bg-[#09122e]/95 p-5 sm:p-8">
                  <div className="flex flex-wrap items-center justify-between gap-3">
                    <h1 className="text-2xl font-black sm:text-4xl">🏆 Awards & virtual prizes</h1>
                    <PrimaryButton outline onClick={() => syncView("menu")}>← BACK</PrimaryButton>
                  </div>
                  <p className="mt-3 text-sm text-slate-300">Unlock one-time achievement medals and coin prizes by playing. These are fictional game rewards, not Ghana cedi cash awards or gambling.</p>
                  <div className="mt-4 grid gap-3 sm:grid-cols-2">
                    {AWARDS.map(a => <article key={a.id} className="rounded-xl border border-white/15 bg-white/[.06] p-4">
                      <p className="text-lg font-extrabold">{progress.milestones.includes(a.id) ? "🥇" : "🔒"} {a.title}</p>
                      <p className="mt-2 text-sm text-slate-300">{a.description}</p>
                      <p className="mt-2 font-extrabold text-amber-300">Prize: {a.prize} coins + 25 XP</p>
                      <p className="mt-2 text-xs font-bold text-cyan-300">{progress.milestones.includes(a.id) ? "AWARDED ✓" : "NOT YET EARNED"}</p>
                    </article>)}
                    <article className="rounded-xl border border-white/15 bg-white/[.06] p-4">
                      <p className="text-lg font-extrabold">{progress.completed.includes("moon") ? "🏅" : "🔒"} Lunar Pioneer</p>
                      <p className="mt-2 text-sm text-slate-300">Return lunar samples to mission control.</p>
                      <p className="mt-2 font-extrabold text-amber-300">500 coins + 200 XP</p>
                    </article>
                    <article className="rounded-xl border border-white/15 bg-white/[.06] p-4">
                      <p className="text-lg font-extrabold">{progress.completed.includes("mars") ? "🏅" : "🔒"} Mars Pathfinder</p>
                      <p className="mt-2 text-sm text-slate-300">Complete a Martian expedition.</p>
                      <p className="mt-2 font-extrabold text-amber-300">800 coins + 350 XP</p>
                    </article>
                  </div>
                  <p className="mt-4 text-sm font-bold text-cyan-200">Your badges: {progress.badges.length ? progress.badges.join(" · ") : "Complete missions to earn your first award."}</p>
                  <div className="mt-4"><PrimaryButton onClick={() => syncView("workshop")}>SPEND COINS IN WORKSHOP</PrimaryButton></div>
                </section>
              )}
              {view === "settings" && (
                <section className="mx-auto max-w-xl rounded-2xl border border-cyan-300/30 bg-slate-950/85 p-6 sm:p-9">
                  <h1 className="text-3xl font-black">Flight settings</h1><p className="mt-3 text-slate-200">Choose handling for your next expedition.</p>
                  <div className="mt-5 flex flex-wrap gap-2"><PrimaryButton outline={progress.mode !== "explorer"} onClick={() => changeMode("explorer")}>EXPLORER MODE</PrimaryButton><PrimaryButton outline={progress.mode !== "pilot"} onClick={() => changeMode("pilot")}>PILOT MODE</PrimaryButton></div>
                  <p className="mt-4 text-sm text-slate-300">Explorer offers gentle steering assistance and landing stabilization. Pilot gives more manual control.</p>
                  <div className="mt-6 flex flex-wrap gap-2"><PrimaryButton outline onClick={() => setMute((v) => !v)}>{mute ? "🔇 EFFECTS OFF" : "🔊 EFFECTS ON"}</PrimaryButton><PrimaryButton onClick={() => syncView("menu")}>SAVE & BACK</PrimaryButton></div>
                  <p className="mt-3 text-xs text-slate-400">Original synthetic mission chimes play after user actions when effects are on. No streamed music is required.</p>
                </section>
              )}
              {message && view !== "workshop" && <p role="status" className="mt-4 rounded-lg bg-[#142e40]/85 p-3 text-sm text-cyan-200">{message}</p>}
            </div>
          </div>
        </div>
      )}

      {view === "game" && mission && (
        <div className={flightLayout.cockpit} data-flight-cockpit>
          {isLaunch && <div aria-hidden className="absolute inset-0 bg-gradient-to-b from-[#08162e] via-[#1c496e] to-[#92b8ce]" style={{ opacity: atmosphere }} />}
          {mission.stage === "orbit" && <div aria-hidden className="absolute inset-x-0 bottom-0 h-[28%] bg-[url('/gigaorbit/earth-orbit.webp')] bg-cover bg-bottom opacity-55 [mask-image:linear-gradient(transparent,black_65%)]" />}
          <div className="absolute inset-0 z-[1]"><Scene mission={mission} /></div>
          <div className="pointer-events-none absolute inset-0 z-[2] bg-gradient-to-b from-[#010715]/50 via-transparent to-[#02091b]/65" />
          <div className={`pointer-events-none absolute ${flightLayout.safeFrame}`}>
          <header className="pointer-events-none absolute inset-x-0 top-0 z-[5] flex items-start justify-between gap-2 px-3 pb-2 pt-3 sm:px-6">
            <div className="max-w-[64%] rounded-xl border border-cyan-300/35 bg-[#03122a]/85 p-2.5 shadow-xl backdrop-blur-sm sm:p-3">
              <p className="text-[9px] font-extrabold uppercase tracking-[.18em] text-cyan-300 sm:text-xs">{rocketFor(mission.rocketId).name} · {stageName(mission.stage)}</p>
              <p className="mt-1 text-xs font-semibold leading-5 text-white sm:text-sm">{objective(mission)}</p>
            </div>
            <button type="button" onClick={() => syncPaused(true)} className="pointer-events-auto min-h-11 rounded-xl border border-white/35 bg-[#06152f]/90 px-3 text-sm font-black text-white">Ⅱ PAUSE</button>
          </header>

          <div className={`pointer-events-none absolute left-3 top-[98px] z-[4] w-[152px] rounded-xl border border-cyan-300/25 bg-[#061327]/80 p-3 text-[11px] shadow-lg backdrop-blur-sm sm:left-6 sm:w-[174px] ${flightLayout.telemetry}`}>
            {mission.stage === "launch" && <><p>ALTITUDE <strong className="float-right text-cyan-200">{mission.altitudeKm.toFixed(1)} km</strong></p><p className="mt-2">SPEED <strong className="float-right text-cyan-200">{Math.round(mission.speed)} m/s</strong></p></>}
            {mission.stage === "orbit" && <><p>ORBIT <strong className="float-right text-cyan-200">{ORBIT_ALTITUDE_KM} km</strong></p><p className="mt-2">STATUS <strong className="float-right text-green-300">STABLE</strong></p></>}
            {mission.stage === "transfer" && <><p>TRANSFER <strong className="float-right text-cyan-200">{Math.round(mission.transfer)}%</strong></p><div className="mt-2 h-2 rounded-full bg-white/20"><div className="h-2 rounded-full bg-cyan-400" style={{ width: `${mission.transfer}%` }} /></div></>}
            {mission.stage === "landing" && <><p>ALTITUDE <strong className="float-right text-cyan-200">{Math.ceil(mission.landingAltitude)} m</strong></p><p className="mt-2">DESCENT <strong className="float-right text-cyan-200">{mission.descent.toFixed(1)} m/s</strong></p><p className="mt-2">TARGET <strong className="float-right text-cyan-200">{Math.abs(mission.offset).toFixed(0)} m</strong></p></>}
            {mission.stage === "eva" && <><p>SAMPLES <strong className="float-right text-cyan-200">{mission.samples}/{SAMPLE_POINTS[mission.destination].length}</strong></p><p className="mt-2">TO TARGET <strong className="float-right text-cyan-200">{Math.round(sampleDistance(mission))} m</strong></p></>}
            <p className="mt-3 border-t border-white/15 pt-2">FUEL <strong className="float-right text-cyan-200">{Math.round(100 * mission.fuel / mission.maxFuel)}%</strong></p>
            <div className="mt-1 h-1.5 rounded-full bg-white/15"><div className="h-1.5 rounded-full bg-cyan-400" style={{ width: `${100 * mission.fuel / mission.maxFuel}%` }}/></div>
            <p className="mt-2">HULL <strong className="float-right text-cyan-200">{Math.round(mission.hull)}/{mission.maxHull}</strong></p>
            <p className="mt-2 text-amber-200">🪙 {progress.credits} coins</p>
          </div>

          {!["complete", "failed", "eva"].includes(mission.stage) && (
            <div className={`pointer-events-auto absolute right-3 top-[94px] z-[6] flex max-w-[42%] flex-col gap-2 sm:right-6 ${flightLayout.supplies}`}>
              <button type="button" disabled={paused || progress.inventory.fuelCell < 1 || mission.fuel >= mission.maxFuel - 0.01}
                onClick={() => activateKit("fuelCell")} className="min-h-11 rounded-lg border border-cyan-300/40 bg-[#06243d]/85 px-2 text-[11px] font-bold text-cyan-100 backdrop-blur-sm disabled:opacity-45">
                ⛽ REFUEL +35 ({progress.inventory.fuelCell})
              </button>
              <button type="button" disabled={paused || progress.inventory.repairKit < 1 || mission.hull >= mission.maxHull - 0.01}
                onClick={() => activateKit("repairKit")} className="min-h-11 rounded-lg border border-orange-300/40 bg-[#2c2037]/85 px-2 text-[11px] font-bold text-orange-100 backdrop-blur-sm disabled:opacity-45">
                🛠️ REPAIR +35 ({progress.inventory.repairKit})
              </button>
            </div>
          )}
          {mission.stage === "orbit" && <div className="pointer-events-auto absolute bottom-[11%] left-1/2 z-[7] w-max max-w-[94%] -translate-x-1/2"><PrimaryButton onClick={() => performAction("transfer")}>🪐 BEGIN {mission.destination.toUpperCase()} TRANSFER</PrimaryButton></div>}
          {mission.stage === "complete" && <div className="pointer-events-auto absolute inset-0 z-[9] grid place-items-center overflow-auto bg-[#03091d]/88 p-4 backdrop-blur-md">
            <div className="w-full max-w-lg rounded-3xl border border-cyan-200/40 bg-gradient-to-br from-[#0b2746] to-[#1b1240] p-6 text-center shadow-2xl">
              <p className="text-5xl">🏆</p><h2 className="mt-3 text-3xl font-black">MISSION COMPLETED!</h2>
              {mission.trial ? <>
                <p className="mt-3 text-cyan-100">{mission.message} Time: {mission.seconds.toFixed(1)} s.</p>
                <p className="mt-3 text-lg font-black text-amber-300">{trialCoins ? `+${trialCoins} coins · +20 XP` : "Today’s coin reward already earned."}</p>
                <div className="mt-5 flex flex-wrap justify-center gap-3">
                  <PrimaryButton onClick={openTrials}>FLIGHT TRIALS</PrimaryButton>
                  <PrimaryButton outline onClick={resetForNewMission}>FLY AGAIN</PrimaryButton>
                </div>
              </> : <>
              <p className="mt-3 text-cyan-100">Samples returned safely from the {mission.destination === "moon" ? "Moon" : "Martian surface"}.</p>
              <p className="mt-3 text-lg font-black text-amber-300">{mission.awarded ? `+${mission.destination === "moon" ? 500 : 800} credits · +${mission.destination === "moon" ? 200 : 350} XP` : "Replay complete · First-clear rewards already secured"}</p>
              <p className="mt-2 text-xs text-slate-300">First-completion rewards are awarded once. Mars unlocks after the Moon.</p>
              <div className="mt-6 flex flex-col justify-center gap-3 sm:flex-row">
                <PrimaryButton onClick={() => { setSavedMission(null); backToMenu(); }}>MISSION CONTROL</PrimaryButton>
                <PrimaryButton outline onClick={() => { setSavedMission(null); syncView("awards"); }}>🏆 VIEW AWARDS</PrimaryButton>
                <PrimaryButton outline onClick={() => start(mission.destination === "moon" ? "mars" : "moon")} disabled={mission.destination === "moon" && !canChoose("mars", progress)}>NEXT MISSION</PrimaryButton>
              </div>
              </>}
            </div>
          </div>}
          {mission.stage === "failed" && <div className="pointer-events-auto absolute inset-0 z-[9] grid place-items-center overflow-auto bg-[#03091d]/85 p-4">
            <div className="w-full max-w-md rounded-3xl border border-orange-400/50 bg-[#101932] p-6 text-center">
              <p className="text-4xl">⚠️</p><h2 className="mt-3 text-2xl font-black">MISSION INTERRUPTED</h2>
              <p className="mt-3 text-sm text-orange-100">{mission.message}</p>
              <p className="mt-3 text-xs text-amber-100">{mission.trial ? "Flight trials are free to retry." : "Hard landings reduce hull integrity. Repair it in the workshop; retrying missions is free."}</p>
              <div className="mt-6 flex flex-wrap justify-center gap-3"><PrimaryButton onClick={resetForNewMission}>RETRY FOR FREE</PrimaryButton><PrimaryButton outline onClick={backToMenu}>MAIN MENU</PrimaryButton></div>
            </div>
          </div>}
          {!["complete", "failed", "orbit"].includes(mission.stage) && !paused && (
            <div className={`pointer-events-none absolute inset-x-0 bottom-0 z-[5] flex items-end justify-between gap-2 px-3 pb-8 *:pointer-events-auto sm:px-8 ${flightLayout.controls}`}>
              <Joystick key={String(portrait)} sideways={portrait} onChange={(val) => { motionRef.current.x = val.x; motionRef.current.y = val.y; }} />
              <div className="flex max-w-[58%] flex-col items-end gap-2">
                {mission.stage === "launch" && (
                  <>
                    <div className="rounded-lg border border-white/20 bg-[#061427]/80 px-2 py-1 text-xs font-black">THRUST {Math.round(mission.throttle * 100)}%</div>
                    <div className="flex flex-wrap justify-end gap-2">
                      <HoldButton label="THRUST −" color="gray" onStart={() => { motionRef.current.throttleDelta = -1; }} onEnd={() => { motionRef.current.throttleDelta = 0; }} />
                      <HoldButton label="THRUST +" onStart={() => { motionRef.current.throttleDelta = 1; }} onEnd={() => { motionRef.current.throttleDelta = 0; }} />
                    </div>
                    <div className="flex flex-wrap justify-end gap-2">
                      <HoldButton label="BOOST" color="orange" onStart={() => { motionRef.current.boost = true; }} onEnd={() => { motionRef.current.boost = false; }} />
                      <button type="button" disabled={mission.altitudeKm < STAGE_ALTITUDE_KM || mission.staged} onClick={() => performAction("stage")} className="min-h-11 rounded-xl border border-cyan-100 bg-cyan-300 px-4 text-xs font-black text-[#061328] disabled:opacity-40 enabled:ring-2 enabled:ring-cyan-100/65">{mission.staged ? "STAGED ✓" : "SEPARATE STAGE"}</button>
                    </div>
                  </>
                )}
                {mission.stage === "transfer" && (
                  <>
                    <div className="flex flex-wrap justify-end gap-2">
                      <HoldButton label="THRUST −" onStart={() => { motionRef.current.throttleDelta = -1; }} onEnd={() => { motionRef.current.throttleDelta = 0; }} />
                      <HoldButton label="THRUST +" onStart={() => { motionRef.current.throttleDelta = 1; }} onEnd={() => { motionRef.current.throttleDelta = 0; }} />
                    </div>
                    <HoldButton label="BOOST BURN" color="orange" onStart={() => { motionRef.current.boost = true; }} onEnd={() => { motionRef.current.boost = false; }} />
                  </>
                )}
                {mission.stage === "landing" && (
                  <>
                    <div className="rounded-lg border border-white/20 bg-[#061427]/80 px-2 py-1 text-xs">THRUST {Math.round(mission.throttle * 100)}%</div>
                    <div className="flex flex-wrap justify-end gap-2">
                      <HoldButton label="THRUST −" onStart={() => { motionRef.current.throttleDelta = -1; }} onEnd={() => { motionRef.current.throttleDelta = 0; }} />
                      <HoldButton label="THRUST +" onStart={() => { motionRef.current.throttleDelta = 1; }} onEnd={() => { motionRef.current.throttleDelta = 0; }} />
                    </div>
                    <div className="flex flex-wrap justify-end gap-2">
                      <HoldButton label="BRAKE" color="orange" onStart={() => { motionRef.current.brake = true; }} onEnd={() => { motionRef.current.brake = false; }} />
                      <button type="button" disabled={mission.gear} onClick={() => performAction("gear")} className="min-h-11 rounded-xl bg-cyan-300 px-3 text-xs font-black text-[#061328] disabled:bg-emerald-600 disabled:text-white">{mission.gear ? "GEAR ✓" : "DEPLOY GEAR"}</button>
                    </div>
                  </>
                )}
                {mission.stage === "eva" && (
                  <>
                    <p className="max-w-[180px] rounded-lg bg-[#06142b]/80 p-2 text-right text-[11px] text-cyan-100">{mission.samples === SAMPLE_POINTS[mission.destination].length ? "Return to the rocket (0,0)" : "Follow the glowing cyan sample"}</p>
                    <div className="flex gap-2">
                      <HoldButton label="RUN" color="gray" onStart={() => { motionRef.current.boost = true; }} onEnd={() => { motionRef.current.boost = false; }} />
                      <HoldButton label="JUMP" color="orange" onStart={() => { motionRef.current.jump = true; }} onEnd={() => { motionRef.current.jump = false; }} />
                    </div>
                    <button type="button" onClick={performInteract} disabled={!canInteract(mission)} className="min-h-[54px] rounded-xl border border-white/30 bg-gradient-to-r from-cyan-300 to-blue-500 px-5 text-sm font-black text-[#06162c] disabled:cursor-not-allowed disabled:opacity-55">{mission.samples === SAMPLE_POINTS[mission.destination].length ? "RETURN SAMPLE" : "COLLECT SAMPLE"}</button>
                  </>
                )}
              </div>
            </div>
          )}
          {paused && <div className="pointer-events-auto absolute inset-0 z-[9] grid place-items-center overflow-auto bg-[#010617]/90 p-4">
            <div className="w-full max-w-sm rounded-2xl border border-cyan-300/40 bg-[#101931] p-6 text-center">
              <h2 className="text-3xl font-black">PAUSED</h2><p className="my-3 text-sm text-slate-300">Your mission and progress are saved on this device.</p>
              <div className="flex flex-col gap-3"><PrimaryButton onClick={() => syncPaused(false)}>RESUME MISSION</PrimaryButton><PrimaryButton outline onClick={openWorkshopFromFlight}>VISIT WORKSHOP (FLIGHT SAVED)</PrimaryButton><PrimaryButton outline onClick={resetForNewMission}>RESTART MISSION</PrimaryButton><PrimaryButton outline onClick={backToMenu}>SAVE & MAIN MENU</PrimaryButton></div>
            </div>
          </div>}
          {message && !paused && !["complete", "failed"].includes(mission.stage) && <div role="status" className="pointer-events-none absolute left-1/2 top-3 z-[6] hidden w-[min(33vw,360px)] xl:block -translate-x-1/2 rounded-lg bg-[#072542]/75 px-3 py-1.5 text-center text-[10px] font-semibold text-cyan-100 sm:text-xs">{message}</div>}
          <p className="pointer-events-none absolute bottom-1.5 left-1/2 z-[4] w-max -translate-x-1/2 text-[9px] tracking-wide text-slate-300">GIGAORBIT WEB</p>
          </div>
        </div>
      )}
      {showIntro && <LaunchSplash onSkip={() => setShowIntro(false)} />}
    </main>
  );
}
