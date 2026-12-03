"use client";

import { useFrame } from "@react-three/fiber";
import { useMemo, useRef } from "react";
import { type Group, Shape, Vector2 } from "three";
import type { RocketDesign } from "@/lib/gigaorbit/fleet";

type Profile = [radius: number, height: number][];

function Shell({ profile, color, metal = 0.36 }: { profile: Profile; color: string; metal?: number }) {
  const points = useMemo(() => profile.map(([r, y]) => new Vector2(r, y)), [profile]);
  return (
    <mesh>
      <latheGeometry args={[points, 36]} />
      <meshStandardMaterial color={color} metalness={metal} roughness={0.32} />
    </mesh>
  );
}

function Nozzle({ radius, throttle, plasma = false }: { radius: number; throttle: number; plasma?: boolean }) {
  const plume = useRef<Group>(null);
  useFrame(({ clock }) => {
    if (plume.current) plume.current.scale.y = (0.6 + throttle * 0.65) * (1 + 0.06 * Math.sin(clock.elapsedTime * 36));
  });
  return (
    <group scale={radius}>
      <Shell profile={[[0.54, -0.36], [0.86, -0.94], [1, -0.92], [0.93, -0.82], [0.55, 0.0], [0.47, 0.35], [0.13, 0.35]]} color="#4b505a" metal={0.55} />
      {throttle > 0.05 && (
        <group ref={plume} position={[0, -0.82, 0]}>
          <mesh position={[0, -3.1, 0]} rotation={[0, 0, Math.PI]}>
            <coneGeometry args={[0.91, 6.2, 18]} />
            <meshBasicMaterial color={plasma ? "#6197ff" : "#fc8031"} transparent opacity={0.42} depthWrite={false} />
          </mesh>
          <mesh position={[0, -1.75, 0]} rotation={[0, 0, Math.PI]}>
            <coneGeometry args={[0.66, 3.5, 18]} />
            <meshBasicMaterial color={plasma ? "#dbf8ff" : "#fff1b7"} />
          </mesh>
        </group>
      )}
    </group>
  );
}

function Collar({ radius, y, color }: { radius: number; y: number; color: string }) {
  return (
    <mesh position={[0, y, 0]}>
      <cylinderGeometry args={[radius, radius, 0.045, 36]} />
      <meshStandardMaterial color={color} metalness={0.45} roughness={0.44} />
    </mesh>
  );
}

function FirstStage({ design, throttle }: { design: RocketDesign; throttle: number }) {
  const { width: r, height, color, accent, engines, boosters, reusable, airframe } = design;
  const bottom = -height / 2;
  const top = height * 0.17;
  return (
    <>
      <Shell profile={[[0, bottom], [r * 0.88, bottom], [r, bottom + 0.25], [r, top], [r * 0.96, top + 0.06]]} color={color} />
      <Shell profile={[[r * 0.89, bottom + 0.03], [r * 1.005, bottom + 0.28], [r * 1.005, bottom + 0.43]]} color="#343943" />
      {[bottom + 0.59, -0.32, top - 0.16].map((y) => <Collar key={y} radius={r * 1.012} y={y} color={accent} />)}
      {Array.from({ length: 8 }, (_, i) => {
        const theta = i * Math.PI / 4;
        return <mesh key={i} position={[Math.sin(theta) * r, bottom + 0.75, Math.cos(theta) * r]} rotation={[0, theta, 0]}>
          <boxGeometry args={[0.034, 0.38, 0.024]} />
          <meshStandardMaterial color={accent} metalness={0.4} roughness={0.5} />
        </mesh>;
      })}
      {Array.from({ length: engines }, (_, i) => {
        const theta = i * Math.PI * 2 / engines;
        const spread = engines === 1 || (engines === 7 && i === 0) ? 0 : r * 0.64;
        const angle = engines === 7 ? (i - 1) * Math.PI / 3 : theta;
        return <group key={i} position={[Math.cos(angle) * spread, bottom, Math.sin(angle) * spread]}>
          <Nozzle radius={r * (engines === 1 ? 0.58 : engines === 7 ? 0.28 : 0.34)} throttle={throttle} plasma={airframe === "ring"} />
        </group>;
      })}
      {Array.from({ length: boosters }, (_, i) => {
        const angle = Math.PI / 2 + i * Math.PI * 2 / boosters;
        const boosterRadius = r * (airframe === "tri-core" ? 0.84 : 0.52);
        const span = r + boosterRadius * 0.9;
        return <group key={i} position={[Math.sin(angle) * span, bottom + 0.03, Math.cos(angle) * span]}>
          <Shell profile={[[0, 0], [boosterRadius * 0.81, 0], [boosterRadius, 0.21], [boosterRadius, height * 0.58], [boosterRadius * 0.62, height * 0.68], [0, height * (airframe === "tri-core" ? 0.84 : 0.73)]]} color={airframe === "tri-core" ? "#b16e2c" : "#e4e5de"} />
          <Collar radius={boosterRadius * 1.015} y={height * 0.14} color="#34404c" />
          <Collar radius={boosterRadius * 1.015} y={height * 0.54} color={accent} />
          <Nozzle radius={boosterRadius * 0.73} throttle={throttle} />
        </group>;
      })}
      {reusable && Array.from({ length: 4 }, (_, i) => (
        <group key={i} rotation={[0, i * Math.PI / 2, 0]}>
          <mesh position={[0, bottom + 0.49, r + 0.03]} rotation={[-0.15, 0, 0]}>
            <boxGeometry args={[0.18, 0.85, 0.11]} />
            <meshStandardMaterial color="#434952" metalness={0.25} roughness={0.55} />
          </mesh>
          <mesh position={[0, top - 0.22, r + 0.055]}>
            <boxGeometry args={[0.24, 0.13, 0.16]} />
            <meshStandardMaterial color="#4d5359" />
          </mesh>
        </group>
      ))}
    </>
  );
}

function DeltaWings({ accent }: { accent: string }) {
  const wing = useMemo(() => {
    const shape = new Shape();
    shape.moveTo(0, 0.68);
    shape.lineTo(0.54, 0.08);
    shape.lineTo(1.12, -0.52);
    shape.lineTo(0.91, -0.67);
    shape.lineTo(0, -0.46);
    shape.closePath();
    return shape;
  }, []);
  const bevel = useMemo(() => ({ depth: 0.09, bevelEnabled: true, bevelSize: 0.035, bevelThickness: 0.025, bevelSegments: 2 }), []);
  return (
    <>
      {[-1, 1].map((sign) => (
        <group key={sign} position={[sign * 0.30, 0, -0.11]} rotation={[0, sign === 1 ? 0 : Math.PI, 0]}>
          <mesh><extrudeGeometry args={[wing, bevel]} /><meshStandardMaterial color="#b9cbdc" metalness={0.44} roughness={0.35} /></mesh>
          <mesh position={[0.72, -0.38, 0.14]} rotation={[0, 0, 0.83]}>
            <boxGeometry args={[0.045, 0.55, 0.02]} /><meshStandardMaterial color={accent} />
          </mesh>
        </group>
      ))}
      <mesh position={[0, -0.28, -0.42]} rotation={[Math.PI / 2, 0, 0]}>
        <extrudeGeometry args={[wing, bevel]} /><meshStandardMaterial color="#4a6178" metalness={0.5} />
      </mesh>
    </>
  );
}

function ExpeditionStage({ design, shoulder }: { design: RocketDesign; shoulder: number }) {
  const truss = design.airframe === "truss";
  return (
    <>
      {!truss && (
        <mesh rotation={[1.24, 0.1, 0]}>
          <torusGeometry args={[0.94, 0.09, 10, 48]} />
          <meshStandardMaterial color="#526480" metalness={0.56} roughness={0.28} emissive="#174664" emissiveIntensity={0.24} />
        </mesh>
      )}
      {(truss ? [-Math.PI / 2, Math.PI / 2] : Array.from({ length: 4 }, (_, i) => Math.PI / 4 + i * Math.PI / 2)).map((angle) => (
        <group key={angle} rotation={[0, angle, 0]}>
          <mesh position={[0, -0.11, 0.63]} rotation={[Math.PI / 2, 0, 0]}>
            <cylinderGeometry args={[0.045, 0.065, 0.70, 8]} />
            <meshStandardMaterial color={design.accent} metalness={0.48} />
          </mesh>
          <group position={[0, 0, truss ? 0.76 : 0.94]}>
            <Shell profile={[[0, -0.46], [0.15, -0.41], [0.2, -0.27], [0.2, 0.24], [0.14, 0.44], [0, 0.51]]} color={truss ? "#c99e65" : "#8c9abe"} />
            <Collar radius={0.204} y={0.09} color={design.accent} />
            <Collar radius={0.195} y={-0.28} color="#263449" />
          </group>
        </group>
      ))}
      <mesh position={[0, shoulder * 0.52, design.width]}>
        <boxGeometry args={[0.30, 0.14, 0.07]} />
        <meshStandardMaterial color="#aee7ff" emissive="#274368" emissiveIntensity={0.42} metalness={0.36} />
      </mesh>
    </>
  );
}

function UpperStage({ design, throttle, detached }: { design: RocketDesign; throttle: number; detached: boolean }) {
  const { width: r, height, nose, accent, airframe } = design;
  const bottom = height * 0.17;
  const shoulder = height * 0.38;
  const tip = height * 0.66;
  const fairing = nose === "cargo" ? r * 1.22 : r;
  const fittings = (bottom + shoulder) / 2;
  return (
    <group position={[0, detached ? -height * 0.38 : 0, 0]}>
      <Shell profile={[[0.07, bottom], [r * 0.92, bottom], [r, bottom + 0.10], [airframe === "truss" ? r * 0.62 : r, fittings], [r, shoulder]]} color={airframe ? design.color : "#c5cdd1"} />
      <Shell profile={[
        [r, shoulder - 0.04], [fairing, shoulder + 0.06],
        [fairing, shoulder + (nose === "cargo" ? 0.41 : 0.13)],
        [fairing * 0.78, tip - 0.3], [fairing * 0.38, tip - 0.07], [0, tip],
      ]} color={airframe === "ring" ? "#9b9acc" : nose === "capsule" ? "#afb9c0" : "#e6e7e3"} />
      <Collar radius={r * 1.016} y={bottom + 0.13} color={accent} />
      <Collar radius={r * 1.016} y={shoulder - 0.07} color="#464e58" />
      {nose === "capsule" && (
        <mesh position={[0, shoulder + 0.19, r * 0.96]}>
          <boxGeometry args={[r * 0.67, 0.105, 0.024]} />
          <meshStandardMaterial color="#223342" metalness={0.38} roughness={0.22} />
        </mesh>
      )}
      {airframe === "delta" && <group position={[0, bottom + 0.6, 0]}>
        <DeltaWings accent={accent} />
        <mesh position={[0, 0.75, r * 0.92]} rotation={[-0.14, 0, 0]}>
          <boxGeometry args={[0.28, 0.18, 0.08]} /><meshStandardMaterial color="#213f63" metalness={0.57} />
        </mesh>
      </group>}
      {(airframe === "truss" || airframe === "ring") && <group position={[0, fittings, 0]}>
        <ExpeditionStage design={design} shoulder={shoulder - bottom} />
      </group>}
      {detached && <group position={[0, bottom, 0]}><Nozzle radius={r * 0.51} throttle={throttle} plasma={airframe === "ring"} /></group>}
    </group>
  );
}

export function RocketModel({ design, staged = false, throttle = 0 }: { design: RocketDesign; staged?: boolean; throttle?: number }) {
  const booster = useRef<Group>(null);
  const separation = useRef({ staged, time: staged ? 3 : 0 });
  useFrame((_, dt) => {
    if (!booster.current) return;
    if (separation.current.staged !== staged) {
      separation.current = { staged, time: 0 };
      if (!staged) {
        booster.current.visible = true;
        booster.current.position.set(0, 0, 0);
        booster.current.rotation.set(0, 0, 0);
      }
    }
    if (staged) {
      separation.current.time += dt;
      const t = separation.current.time;
      booster.current.visible = t < 2.5;
      booster.current.position.set(-0.24 * t, -0.82 * t - 0.92 * t * t, -0.65 * t);
      booster.current.rotation.z = -0.18 * t;
    }
  });
  return (
    <group key={design.id}>
      <group ref={booster} visible={!staged}>
        <FirstStage design={design} throttle={staged ? 0 : throttle} />
      </group>
      <UpperStage design={design} throttle={throttle} detached={staged} />
    </group>
  );
}
