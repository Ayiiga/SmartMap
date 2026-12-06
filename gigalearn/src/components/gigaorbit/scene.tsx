"use client";

import Image from "next/image";
import { sampleTarget, type Mission } from "@/lib/gigaorbit/engine";
import type { RocketId } from "@/lib/gigaorbit/fleet";

const assets = "/gigaorbit";
const clamp = (value: number, min: number, max: number) => Math.max(min, Math.min(max, value));

function Photo({ name, className = "" }: { name: string; className?: string }) {
  return <Image fill unoptimized sizes="100vw" src={`${assets}/${name}.webp`} alt="" className={className} />;
}

const launcherArt: Record<RocketId, string> = {
  pioneer: "flight-rocket",
  swift: "flight-rocket-atlas",
  kestrel: "flight-rocket-reusable",
  atlas: "flight-rocket-atlas",
  horizon: "flight-rocket",
  titan: "flight-rocket-heavy",
  "vela-x": "flight-rocket-reusable",
  equinox: "flight-rocket-atlas",
  "astra-nova": "flight-rocket-heavy",
  "zenith-prime": "flight-rocket-reusable",
};

export function FleetPreview({ rocketId }: { rocketId: RocketId }) {
  return <div className="relative h-full w-full"><Photo name={launcherArt[rocketId]} className="object-contain p-3" /></div>;
}

export function GigaOrbitScene({ mission, close }: { mission: Mission; close: boolean }) {
  const { stage, destination } = mission;
  const surface = stage === "landing" || stage === "eva" || stage === "complete";
  const eva = stage === "eva" || stage === "complete";
  const launching = stage === "launch" && !mission.staged;
  const backdrop = surface ? `surface-${destination}` : stage === "transfer" ? `approach-${destination}` : stage === "launch" && mission.altitudeKm < 35 ? "flight-launch" : "flight-earth";
  const subject = eva ? "flight-astronaut" : stage === "landing" ? "flight-lander" : launching ? launcherArt[mission.rocketId] : "flight-capsule";
  const target = eva ? sampleTarget(mission) : null;
  const relativeX = (target?.x ?? 0) - mission.evaX;
  const relativeZ = (target?.z ?? 0) - mission.evaZ;
  const deltaX = clamp(relativeX * 2.8, -24, 24);
  const deltaY = clamp(relativeZ * 2, -28, 14);
  const heading = clamp(mission.heading, -25, 25);
  const thrust = stage === "launch" || stage === "transfer" || stage === "landing";
  const scale = close ? 1.22 : 1;
  const subjectX = stage === "landing" ? clamp(mission.offset / 3, -20, 20) : heading * 0.36;
  const subjectY = eva ? 59 - clamp(mission.evaY * 4, 0, 21) : stage === "landing" ? 43 - clamp(mission.landingAltitude / 42, 0, 14) : 46;

  return (
    <div className="absolute inset-0 overflow-hidden bg-[#03060d]" aria-hidden="true" data-orbit-scene={stage}>
      <div className="absolute inset-0" style={{ transform: `translate(${eva ? clamp(-mission.evaX / 5, -7, 7) : -heading / 9}%, ${eva ? clamp(mission.evaZ / 10, -5, 5) : 0}%) scale(${close ? 1.27 : 1.17})` }}>
        <Photo name={backdrop} className="object-cover" />
      </div>
      {eva && (
        <div className="absolute w-[22%] max-w-52" style={{ height: "28%", left: `${50 + clamp(-mission.evaX * 2.8, -23, 23)}%`, top: `${55 + clamp(-mission.evaZ * 2, -21, 12)}%`, transform: "translate(-50%, -50%)" }}>
          <Photo name="flight-lander" className="object-contain" />
        </div>
      )}
      {eva && (
        <div className="absolute h-[21%] w-[23%] max-w-48" style={{ left: `${50 + clamp((8 - mission.evaX) * 2.8, -31, 31)}%`, top: `${60 + clamp((-5 - mission.evaZ) * 2, -14, 18)}%`, transform: "translate(-50%, -50%)" }}>
          <Photo name="flight-rover" className="object-contain" />
        </div>
      )}
      {stage === "landing" && (
        <div className="absolute left-1/2 top-[67%] h-[5%] w-[13%] -translate-x-1/2 rounded-[50%] border border-cyan-100/65 shadow-[0_0_12px_#58deff77]" />
      )}
      <div className="absolute w-[35%] max-w-[330px]" style={{
        left: `${50 + (eva ? 0 : subjectX)}%`, top: `${subjectY}%`,
        height: eva ? "49%" : launching ? "55%" : "47%",
        transform: `translate(-50%, -50%) rotate(${eva ? 0 : heading / 2}deg) scale(${scale})`,
        filter: "drop-shadow(0 8px 9px #0009)",
      }}>
        {thrust && mission.throttle > 0.12 && (
          <div className="absolute left-1/2 top-[93%] h-[34%] w-[13%] -translate-x-1/2 rounded-[45%_45%_90%_90%] bg-gradient-to-b from-white via-amber-300 to-transparent blur-sm" style={subject === "flight-capsule" ? { left: "-4%", top: "40%", transform: "rotate(90deg)", opacity: mission.throttle } : { opacity: Math.min(1, mission.throttle + 0.15) }} />
        )}
        <Photo name={subject} className="object-contain" />
      </div>
      {target && (
        <span className="absolute size-2.5 -translate-x-1/2 -translate-y-1/2 rounded-full border border-white bg-cyan-300 shadow-[0_0_12px_4px_#22d3ee80]" style={{ left: `${50 + deltaX}%`, top: `${78 + deltaY}%` }} />
      )}
    </div>
  );
}
