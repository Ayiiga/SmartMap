export type RocketDesign = {
  id: string;
  name: string;
  type: string;
  description: string;
  price: number;
  fuel: number;
  thrust: number;
  burn: number;
  agility: number;
  color: string;
  accent: string;
  width: number;
  height: number;
  nose: "ogive" | "capsule" | "cargo";
  engines: number;
  boosters: 0 | 2 | 4;
  reusable?: boolean;
};

export const FLEET = [
  { id: "pioneer", name: "Pioneer", type: "Orbital trainer", description: "A compact two-stage launcher with predictable steering.", price: 0, fuel: 100, thrust: 1, burn: 1, agility: 1, color: "#e5e9ea", accent: "#246389", width: 0.42, height: 3.35, nose: "capsule", engines: 1, boosters: 0 },
  { id: "swift", name: "Swift", type: "Light orbital launcher", description: "A narrow airframe that responds quickly to steering inputs.", price: 0, fuel: 100, thrust: 0.98, burn: 0.83, agility: 1.28, color: "#aebbc2", accent: "#273947", width: 0.32, height: 3.85, nose: "ogive", engines: 1, boosters: 0 },
  { id: "kestrel", name: "Kestrel", type: "Reusable booster", description: "Three engines and folded landing legs give this launcher a distinctive first stage.", price: 120, fuel: 105, thrust: 1.12, burn: 1.06, agility: 1.1, color: "#bac1c4", accent: "#37464a", width: 0.46, height: 3.75, nose: "ogive", engines: 3, boosters: 0, reusable: true },
  { id: "atlas", name: "Atlas", type: "Twin-booster launcher", description: "Strap-on boosters give it a fast climb, at the cost of a higher fuel burn.", price: 180, fuel: 110, thrust: 1.29, burn: 1.25, agility: 0.84, color: "#d0a078", accent: "#555c67", width: 0.49, height: 3.7, nose: "capsule", engines: 3, boosters: 2 },
  { id: "horizon", name: "Horizon", type: "Deep-space launcher", description: "A long-range configuration with good fuel economy during transfer.", price: 220, fuel: 125, thrust: 1.04, burn: 0.76, agility: 0.93, color: "#e1eadc", accent: "#356352", width: 0.43, height: 4.2, nose: "ogive", engines: 3, boosters: 0 },
  { id: "titan", name: "Titan", type: "Heavy cargo launcher", description: "A broad cargo fairing, a five-engine core and four strap-on boosters.", price: 300, fuel: 130, thrust: 1.37, burn: 1.38, agility: 0.72, color: "#deded4", accent: "#803d24", width: 0.59, height: 4, nose: "cargo", engines: 5, boosters: 4 },
] as const satisfies readonly RocketDesign[];

export type RocketId = (typeof FLEET)[number]["id"];
export const STARTER_ROCKETS = FLEET.filter((rocket) => rocket.price === 0).map((rocket) => rocket.id);

export function isRocketId(value: unknown): value is RocketId {
  return FLEET.some((rocket) => rocket.id === value);
}

export function rocketFor(id: RocketId) {
  return FLEET.find((rocket) => rocket.id === id) ?? FLEET[0];
}
