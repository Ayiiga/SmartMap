export const FLIGHT_TRIALS = [
  { id: "ascent", title: "Orbital Insertion", objective: "Separate the first stage, reach orbit and keep at least 70% fuel.", coins: 55 },
  { id: "touchdown", title: "Precision Touchdown", objective: "Deploy gear and touch down within 6 m of the beacon at no more than 4.5 m/s.", coins: 65 },
  { id: "survey", title: "Lunar Field Survey", objective: "Collect both lunar samples and return to the lander.", coins: 50 },
] as const;

export type TrialId = (typeof FLIGHT_TRIALS)[number]["id"];
export type Trial = { id: TrialId; day: number };
export type TrialRecords = Partial<Record<TrialId, { day: number; seconds: number }>>;

export function missionDay() {
  return Math.floor(Date.now() / 86_400_000);
}

export function isTrialDay(day: unknown): day is number {
  return typeof day === "number" && Number.isInteger(day) && day >= 0 && day < 100_000;
}

export function readTrial(value: unknown): Trial | undefined {
  const candidate = value as Partial<Trial> | null;
  if (!candidate || !isTrialDay(candidate.day)) return undefined;
  const item = FLIGHT_TRIALS.find((trial) => trial.id === candidate.id);
  return item ? { id: item.id, day: candidate.day } : undefined;
}

export function readTrialRecords(value: unknown): TrialRecords {
  const candidate = value as TrialRecords | null;
  const records: TrialRecords = {};
  for (const { id } of FLIGHT_TRIALS) {
    const record = candidate?.[id];
    if (record && isTrialDay(record.day) && Number.isFinite(record.seconds) && record.seconds >= 0) {
      records[id] = { day: record.day, seconds: record.seconds };
    }
  }
  return records;
}
