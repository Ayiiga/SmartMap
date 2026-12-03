"use client";

import { Canvas, useFrame } from "@react-three/fiber";
import { Suspense, useMemo, useRef } from "react";
import * as THREE from "three";
import { type Mission, SAMPLE_POINTS } from "@/lib/gigaorbit/engine";
import { rocketFor, type RocketId } from "@/lib/gigaorbit/fleet";
import { RocketModel } from "./rocket-model";

function Lander({ flame, gear }: { flame: boolean; gear: boolean }) {
  return (
    <group>
      <mesh>
        <cylinderGeometry args={[0.57, 0.82, 1.15, 8]} />
        <meshStandardMaterial color="#b99e58" metalness={0.42} roughness={0.45} />
      </mesh>
      <mesh position={[0, 0.65, 0]}>
        <cylinderGeometry args={[0.35, 0.55, 0.67, 8]} />
        <meshStandardMaterial color="#e2e5e4" roughness={0.41} />
      </mesh>
      <mesh position={[0, 0.65, 0.45]}>
        <boxGeometry args={[0.45, 0.22, 0.1]} />
        <meshStandardMaterial color="#1e3c51" roughness={0.21} />
      </mesh>
      <mesh position={[0, -0.71, 0]}>
        <cylinderGeometry args={[0.19, 0.31, 0.32, 24]} />
        <meshStandardMaterial color="#495461" roughness={0.43} />
      </mesh>
      {gear && [0, 1, 2, 3].map((index) => (
        <group key={index} rotation={[0, Math.PI * (index + 0.5) / 2, 0]}>
          <mesh position={[0.76, -0.65, 0]} rotation={[0, 0, 0.55]}>
            <cylinderGeometry args={[0.035, 0.06, 1.1, 8]} />
            <meshStandardMaterial color="#d9cfaf" />
          </mesh>
          <mesh position={[1.04, -1.15, 0]}>
            <cylinderGeometry args={[0.2, 0.25, 0.08, 12]} />
            <meshStandardMaterial color="#9c8a62" />
          </mesh>
        </group>
      ))}
      {flame && <mesh position={[0, -1.33, 0]} rotation={[0, 0, Math.PI]}>
        <coneGeometry args={[0.24, 0.96, 18]} />
        <meshBasicMaterial color="#ffcf84" transparent opacity={0.77} depthWrite={false} />
      </mesh>}
    </group>
  );
}

function Astronaut() {
  return (
    <group>
      <mesh position={[0, 0.95, 0]}>
        <capsuleGeometry args={[0.36, 0.63, 5, 10]} />
        <meshStandardMaterial color="#e9f4ff" roughness={0.55} />
      </mesh>
      <mesh position={[0, 1.78, 0]}>
        <sphereGeometry args={[0.54, 18, 12]} />
        <meshStandardMaterial color="#ffffff" metalness={0.2} roughness={0.24} />
      </mesh>
      <mesh position={[0, 1.75, 0.42]}>
        <sphereGeometry args={[0.40, 18, 12, 0, Math.PI * 2, 0.28, 2.16]} />
        <meshStandardMaterial color="#123c6b" metalness={0.85} roughness={0.12} />
      </mesh>
      <mesh position={[0, 0.99, -0.38]}>
        <boxGeometry args={[0.70, 0.86, 0.35]} />
        <meshStandardMaterial color="#8cb8e5" />
      </mesh>
      <mesh position={[0, 1.05, 0.42]}>
        <boxGeometry args={[0.42, 0.23, 0.08]} />
        <meshStandardMaterial color="#8a4df6" emissive="#421aa4" emissiveIntensity={0.4} />
      </mesh>
      {[-1, 1].map((side) => (
        <group key={side}>
          <mesh position={[side * 0.48, 0.96, 0]} rotation={[0, 0, side * 0.18]}>
            <capsuleGeometry args={[0.17, 0.56, 4, 8]} />
            <meshStandardMaterial color="#dcebf9" />
          </mesh>
          <mesh position={[side * 0.20, 0.05, 0]}>
            <capsuleGeometry args={[0.19, 0.72, 4, 8]} />
            <meshStandardMaterial color="#edf6ff" />
          </mesh>
          <mesh position={[side * 0.20, -0.48, 0.17]}>
            <boxGeometry args={[0.38, 0.24, 0.55]} />
            <meshStandardMaterial color="#a8b6c9" roughness={0.6} />
          </mesh>
        </group>
      ))}
    </group>
  );
}

function LunarRover() {
  return (
    <group position={[9, -1.30, -13]}>
      <mesh position={[0, 0.9, 0]}>
        <boxGeometry args={[3, 0.60, 2.1]} />
        <meshStandardMaterial color="#d5b575" metalness={0.5} />
      </mesh>
      <mesh position={[0, 1.55, -0.30]}>
        <boxGeometry args={[1.5, 0.75, 1.2]} />
        <meshStandardMaterial color="#e8effa" metalness={0.3} />
      </mesh>
      {[-1, 1].map((sx) => [-1, 1].map((sz) => (
        <mesh key={`${sx}-${sz}`} position={[sx * 1.35, 0.37, sz * 0.85]} rotation={[0, 0, Math.PI / 2]}>
          <cylinderGeometry args={[0.55, 0.55, 0.33, 14]} />
          <meshStandardMaterial color="#1f2535" roughness={0.85} />
        </mesh>
      )))}
      <mesh position={[-0.7, 2.25, -0.4]} rotation={[0.25, 0.1, 0]}>
        <boxGeometry args={[1.8, 0.10, 1.3]} />
        <meshStandardMaterial color="#1d66b5" emissive="#0c2960" emissiveIntensity={0.2} />
      </mesh>
    </group>
  );
}

function SpaceStars() {
  const positions = useMemo(() => {
    const points: number[] = [];
    for (let i = 0; i < 140; i += 1) {
      const a = i * 2.39996323;
      const y = (i % 31) * 0.82 - 9;
      const r = 26 + (i % 7) * 3.1;
      points.push(Math.cos(a) * r, y, Math.sin(a) * r - 20);
    }
    return new Float32Array(points);
  }, []);
  return (
    <points>
      <bufferGeometry>
        <bufferAttribute attach="attributes-position" args={[positions, 3]} />
      </bufferGeometry>
      <pointsMaterial color="#c7e8ff" size={0.11} sizeAttenuation />
    </points>
  );
}

function Terrain({ mars }: { mars: boolean }) {
  const rocks = useMemo(() =>
    Array.from({ length: 54 }, (_, i) => {
      const angle = i * 2.399963;
      const radius = 9 + (i % 12) * 3;
      return [Math.cos(angle) * radius, -1.75, Math.sin(angle) * radius - 12, 0.35 + (i % 4) * 0.18] as const;
    }), []);
  return (
    <group>
      <mesh rotation={[-Math.PI / 2, 0, 0]} position={[0, -2.2, -24]} receiveShadow>
        <planeGeometry args={[230, 230, 1, 1]} />
        <meshStandardMaterial color={mars ? "#9b5237" : "#777e90"} roughness={0.99} />
      </mesh>
      {rocks.map(([x, y, z, r], i) => (
        <mesh key={i} position={[x, y, z]} scale={[1.8, 0.48, 1]}>
          <dodecahedronGeometry args={[r, 0]} />
          <meshStandardMaterial color={mars ? "#ad6551" : "#b6bbc6"} roughness={0.95} />
        </mesh>
      ))}
      <mesh position={[0, -2.10, 0]} rotation={[-Math.PI / 2, 0, 0]}>
        <torusGeometry args={[2.6, 0.09, 8, 48]} />
        <meshBasicMaterial color="#5cefdc" transparent opacity={0.9} />
      </mesh>
    </group>
  );
}

function LaunchPad() {
  return (
    <group position={[0, -3.4, 0]}>
      <mesh rotation={[-Math.PI / 2, 0, 0]}>
        <planeGeometry args={[100, 100]} />
        <meshStandardMaterial color="#3d4a47" roughness={1} />
      </mesh>
      <mesh position={[0, 0.35, 0]}>
        <cylinderGeometry args={[2.5, 2.9, 0.7, 12]} />
        <meshStandardMaterial color="#737b81" roughness={0.87} />
      </mesh>
      <group position={[-3.1, 0, -2]}>
        {[-0.42, 0.42].map((x) => (
          <mesh key={x} position={[x, 2.6, 0]}>
            <boxGeometry args={[0.12, 5.2, 0.32]} />
            <meshStandardMaterial color="#6c757a" />
          </mesh>
        ))}
        {Array.from({ length: 7 }, (_, i) => (
          <mesh key={i} position={[0, 0.43 + i * 0.68, 0]} rotation={[0, 0, (i % 2 === 0 ? 1 : -1) * 0.67]}>
            <boxGeometry args={[1.06, 0.09, 0.19]} />
            <meshStandardMaterial color="#858e95" />
          </mesh>
        ))}
      </group>
    </group>
  );
}

function TransferPlanet({ mars, progress }: { mars: boolean; progress: number }) {
  const body = useRef<THREE.Mesh>(null);
  const geometry = useMemo(() => {
    const sphere = new THREE.SphereGeometry(3.15, 72, 48);
    const vertex = sphere.getAttribute("position");
    const colors = new Float32Array(vertex.count * 3);
    const high = new THREE.Color(mars ? "#cd8454" : "#abb1b9");
    const low = new THREE.Color(mars ? "#6c3728" : "#505968");
    const shade = new THREE.Color();
    for (let i = 0; i < vertex.count; i++) {
      const x = vertex.getX(i);
      const y = vertex.getY(i);
      const z = vertex.getZ(i);
      const bands = Math.sin(x * 1.9 + Math.cos(z * 3.2)) * Math.cos(y * 2.6 - z * 2);
      const terrain = Math.sin(z * 7 + x * 4) * Math.cos(y * 9 - x * 2.5);
      const fine = Math.sin(x * 31 + y * 17) * Math.sin(z * 24 - y * 29);
      const polar = mars ? Math.max(0, (Math.abs(y) - 2.65) * 0.9) : 0;
      shade.copy(low).lerp(high, THREE.MathUtils.clamp(0.57 + bands * 0.23 + terrain * 0.12 + fine * 0.05 + polar, 0, 1));
      shade.toArray(colors, i * 3);
    }
    sphere.setAttribute("color", new THREE.BufferAttribute(colors, 3));
    return sphere;
  }, [mars]);
  useFrame((_, dt) => {
    if (body.current) body.current.rotation.y += dt * 0.035;
  });
  return (
    <group position={[4.9, 2.8, -18]} scale={0.50 + progress * 0.010}>
      <mesh ref={body} geometry={geometry}>
        <meshStandardMaterial vertexColors roughness={0.96} />
      </mesh>
    </group>
  );
}

function FlightLighting() {
  return <>
    <hemisphereLight args={["#dceaff", "#5e6370", 1.15]} />
    <directionalLight position={[-5, 6, 7]} color="#fff0dc" intensity={2.9} />
    <directionalLight position={[4, 1, -5]} color="#a2c7ff" intensity={2.2} />
  </>;
}

function PreviewRocket({ id }: { id: RocketId }) {
  const rotation = useRef<THREE.Group>(null);
  useFrame((_, dt) => {
    if (rotation.current) rotation.current.rotation.y += dt * 0.32;
  });
  return <group ref={rotation} position={[0, -0.3, 0]} rotation={[0, 0.3, 0.05]}><RocketModel design={rocketFor(id)} /></group>;
}

export function FleetPreview({ rocketId }: { rocketId: RocketId }) {
  return (
    <Canvas aria-hidden gl={{ alpha: true, antialias: false, powerPreference: "low-power" }} dpr={1}
      camera={{ position: [2.6, 1.25, 10], fov: 37 }}
      fallback={<div className="grid h-full place-items-center text-sm text-slate-300">3D preview requires WebGL.</div>}>
      <FlightLighting />
      <PreviewRocket id={rocketId} />
    </Canvas>
  );
}

function SceneElements({ mission }: { mission: Mission }) {
  const craft = useRef<THREE.Group>(null);
  const pilot = useRef<THREE.Group>(null);
  const isEva = mission.stage === "eva" || mission.stage === "complete";
  const surface = isEva || mission.stage === "landing";
  const mars = mission.destination === "mars";

  useFrame(({ camera, clock }, dt) => {
    const smooth = Math.min(1, dt * 4);
    if (isEva) {
      const location = new THREE.Vector3(mission.evaX, -1.05 + (mission.evaY ?? 0) + Math.sin(clock.elapsedTime * 3.3) * 0.02, mission.evaZ);
      if (pilot.current) pilot.current.position.lerp(location, smooth * 1.6);
      camera.position.lerp(new THREE.Vector3(location.x + 3.1, 4.0, location.z + 10.0), smooth);
      camera.lookAt(location.x, 0.2, location.z - 5.2);
    } else {
      let y = 0.3;
      if (mission.stage === "launch") y = Math.min(0.65, mission.altitudeKm / 72);
      if (mission.stage === "landing") y = -0.25 + Math.min(2.2, mission.landingAltitude / 195);
      if (craft.current) {
        craft.current.position.lerp(new THREE.Vector3(mission.stage === "landing" ? mission.offset * 0.07 : Math.sin(mission.heading / 38) * 1.0, y, 0), smooth * 2);
        craft.current.rotation.z = THREE.MathUtils.lerp(craft.current.rotation.z, -mission.heading / 80, smooth * 2);
        craft.current.rotation.y = THREE.MathUtils.lerp(craft.current.rotation.y, mission.heading / 140, smooth * 2);
        craft.current.rotation.x = THREE.MathUtils.lerp(craft.current.rotation.x, (mission.pitch ?? 0) / 80, smooth * 2);
      }
      camera.position.lerp(new THREE.Vector3(2.6, surface ? 4.6 : 1.75, surface ? 12 : 11.9), smooth);
      camera.lookAt(0, surface ? 0.2 : 0.8, surface ? -4 : 0);
    }
  });

  return (
    <>
      <FlightLighting />
      {mission.stage === "launch" && mission.altitudeKm < 6 ? <LaunchPad /> : <SpaceStars />}
      {mission.stage === "transfer" && <TransferPlanet mars={mars} progress={mission.transfer} />}
      {surface && <Terrain mars={mars} />}
      {!isEva && (
        <group ref={craft} scale={mission.stage === "landing" ? 0.9 : 1.0}>
          {mission.stage === "landing"
            ? <Lander gear={mission.gear} flame={mission.throttle > 0.05 && mission.fuel > 0} />
            : <RocketModel design={rocketFor(mission.rocketId)} staged={mission.staged} throttle={mission.stage === "orbit" || mission.fuel <= 0 ? 0 : mission.throttle} />}
        </group>
      )}
      {isEva && (
        <>
          <group ref={pilot}><Astronaut /></group>
          {SAMPLE_POINTS[mission.destination].map((sample, i) => (
            i >= mission.samples && (
              <group key={i} position={[sample.x, -1.27, sample.z]}>
                <mesh rotation={[0, Math.PI / 4, 0]}>
                  <octahedronGeometry args={[0.7, 0]} />
                  <meshStandardMaterial color="#6cf7ff" emissive="#19bde4" emissiveIntensity={1.4} metalness={0.3} />
                </mesh>
                <pointLight color="#60eaff" intensity={5} distance={8} />
              </group>
            )
          ))}
          <group position={[2.1, -0.7, 1.4]} scale={0.6}><Lander gear flame={false} /></group>
          <LunarRover />
        </>
      )}
    </>
  );
}

export function GigaOrbitScene({ mission }: { mission: Mission }) {
  return (
    <Canvas
      aria-label="Interactive three-dimensional rocket and astronaut view"
      resize={{ offsetSize: true }}
      fallback={<div className="grid h-full place-items-center pb-16 text-sm text-slate-300">3D view requires WebGL. Flight controls are still available.</div>}
      gl={{ alpha: true, antialias: false, powerPreference: "low-power" }}
      dpr={[1, 1.5]}
      camera={{ position: [2.6, 2.5, 10.6], fov: 49, near: 0.1, far: 380 }}
      style={{ width: "100%", height: "100%", touchAction: "none" }}
    >
      <Suspense fallback={null}>
        <SceneElements mission={mission} />
      </Suspense>
    </Canvas>
  );
}
