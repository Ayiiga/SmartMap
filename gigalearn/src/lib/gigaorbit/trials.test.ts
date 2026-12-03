import { describe, expect, it } from "vitest";
import { action, advance, award, interact, newProgress, restoreMission, restoreProgress, SAMPLE_POINTS, type Mission } from "./engine";
import { prepareTrial, recordTrial } from "./economy";

const idle = { x: 0, y: 0, throttleDelta: 0, boost: false, brake: false };
const day = 20_790;

describe("offline flight trials", () => {
  it("requires staging and the target fuel reserve for orbital insertion", () => {
    const initial = prepareTrial({ id: "ascent", day }, newProgress());
    expect(initial.stage).toBe("launch");
    let m = initial;
    for (let i = 0; i < 800 && m.stage === "launch"; i++) {
      m = advance(m.altitudeKm >= 25 ? action(m, "stage") : m, idle, 0.05);
    }
    expect(m.stage).toBe("complete");
    expect(advance({ ...m, staged: true, stage: "launch", fuel: 10 }, idle, 0.05).stage).toBe("failed");
  });

  it("checks stricter safe landing and supports short lunar survey flights", () => {
    const landing = prepareTrial({ id: "touchdown", day }, newProgress());
    const approach = { ...landing, gear: true, landingAltitude: 0.2, descent: 4, offset: 5 };
    expect(advance(approach, idle, 0.05).stage).toBe("complete");
    expect(advance({ ...approach, offset: 9 }, idle, 0.05).stage).toBe("failed");

    let survey = prepareTrial({ id: "survey", day }, newProgress());
    expect(survey.stage).toBe("eva");
    for (const point of SAMPLE_POINTS.moon) survey = interact({ ...survey, evaX: point.x, evaZ: point.z });
    expect(interact({ ...survey, evaX: 0, evaZ: 0 }).stage).toBe("complete");
    expect(restoreMission(JSON.stringify(survey))?.trial).toEqual({ id: "survey", day });
  });

  it("persists the best time and rewards a trial once a day without unlocking Mars", () => {
    const base = newProgress();
    const flight: Mission = { ...prepareTrial({ id: "survey", day }, base), stage: "complete", seconds: 26 };
    const result = recordTrial(base, flight);
    expect(result.coins).toBe(50);
    expect(award(result.progress, flight).completed).toEqual([]);
    const replay = recordTrial(result.progress, { ...flight, seconds: 19 });
    expect(replay.coins).toBe(0);
    const restored = restoreProgress(JSON.stringify(replay.progress));
    expect(restored.trialRecords.survey).toEqual({ day, seconds: 19 });
    expect(recordTrial(restored, { ...flight, trial: { id: "survey", day: day + 1 } }).coins).toBe(50);
    expect(recordTrial(restored, { ...flight, trial: { id: "survey", day: day - 1 } }).coins).toBe(0);
  });
});
