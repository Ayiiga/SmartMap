import { act } from "react";
import { createRoot, type Root } from "react-dom/client";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import GigaOrbitGame from "./game";
import { newProgress } from "@/lib/gigaorbit/engine";
import { prepareTrial } from "@/lib/gigaorbit/economy";
import { missionDay } from "@/lib/gigaorbit/trials";

vi.mock("./flight-layout.module.css", () => ({ default: {} }));
vi.mock("./launch-splash", () => ({ LaunchSplash: () => null }));

// Test real DOM interaction without installing new test dependencies or WebGL.
vi.mock("next/dynamic", () => ({
  default: () => function SceneStub() { return <div data-testid="mission-3d-scene" />; },
}));
vi.mock("next/image", () => ({
  default: (props: Record<string, unknown>) => {
    const { fill: _fill, priority: _priority, sizes: _sizes, unoptimized: _unoptimized, ...attributes } = props;
    return <img {...(attributes as React.ImgHTMLAttributes<HTMLImageElement>)} alt={String(props.alt ?? "")} />;
  },
}));
vi.mock("next/link", () => ({
  default: ({ href, children, ...props }: React.PropsWithChildren<{ href: string }>) => <a href={href} {...props}>{children}</a>,
}));

let container: HTMLDivElement;
let root: Root;
beforeEach(() => {
  (globalThis as typeof globalThis & { IS_REACT_ACT_ENVIRONMENT: boolean }).IS_REACT_ACT_ENVIRONMENT = true;
  window.localStorage.clear();
  vi.stubGlobal("requestAnimationFrame", () => 1);
  vi.stubGlobal("cancelAnimationFrame", () => undefined);
  container = document.createElement("div");
  document.body.appendChild(container);
  root = createRoot(container);
});
afterEach(() => {
  act(() => root.unmount());
  container.remove();
  vi.unstubAllGlobals();
});

function mount(): void {
  act(() => root.render(<GigaOrbitGame />));
}
function clickButton(name: string): HTMLButtonElement {
  const button = Array.from(container.querySelectorAll("button")).find((b) => b.textContent?.includes(name));
  if (!button) throw new Error(`Missing interactive button: ${name}`);
  act(() => button.dispatchEvent(new MouseEvent("click", { bubbles: true })));
  return button;
}
describe("GigaOrbit real browser UI controls", () => {
  it("starts the actual 3D game and pauses/resumes gameplay", () => {
    mount();
    clickButton("START EARTH");
    expect(container.querySelector('[data-testid="mission-3d-scene"]')).not.toBeNull();
    expect(container.textContent).toContain("ROCKET LAUNCH");
    clickButton("PAUSE");
    expect(container.textContent).toContain("RESUME MISSION");
    clickButton("RESUME MISSION");
    expect(container.textContent).toContain("ROCKET LAUNCH");
  });
  it("starts the equipped launcher immediately in portrait and survives rotation", () => {
    let portrait = true;
    const orientation = new EventTarget();
    Object.defineProperty(orientation, "matches", { get: () => portrait });
    vi.stubGlobal("matchMedia", () => orientation);
    mount();
    clickButton("ROCKET WORKSHOP");
    clickButton("Atlas");
    clickButton("UNLOCK & EQUIP");
    expect(container.textContent).toContain("70 coins");
    expect(window.localStorage.getItem("gigaorbit_web_pilot_v1")).toContain('"equippedRocket":"atlas"');
    clickButton("START MOON MISSION");
    expect(container.textContent).toContain("Atlas · ROCKET LAUNCH");
    expect(container.querySelector("[data-flight-cockpit]")).not.toBeNull();
    expect(container.querySelector('[data-testid="mission-3d-scene"]')).not.toBeNull();
    act(() => {
      portrait = false;
      orientation.dispatchEvent(new Event("change"));
    });
    expect(container.textContent).toContain("Atlas · ROCKET LAUNCH");
    expect(container.querySelector('[data-testid="mission-3d-scene"]')).not.toBeNull();
  });
  it("shows coin prices for the advanced fleet and prevents spending beyond the balance", () => {
    mount();
    clickButton("ROCKET WORKSHOP");
    clickButton("Advanced fleet");
    expect(container.textContent).toContain("Vela X");
    expect(container.textContent).toContain("Equinox");
    expect(container.textContent).toContain("Astra Nova");
    expect(container.textContent).toContain("Zenith Prime");
    clickButton("Zenith Prime");
    expect(clickButton("UNLOCK & EQUIP · 1800 COINS").disabled).toBe(true);
    expect(container.textContent).toContain("1,550 more coins");
  });
  it("clears a completed checkpoint so a resumed trial can be replayed", () => {
    const mission = prepareTrial({ id: "survey", day: missionDay() }, newProgress());
    window.localStorage.setItem("gigaorbit_web_mission_v1", JSON.stringify({ ...mission, samples: 2 }));
    mount();
    clickButton("CONTINUE SAVED FLIGHT");
    clickButton("RETURN SAMPLE");
    expect(window.localStorage.getItem("gigaorbit_web_mission_v1")).toBeNull();
    clickButton("FLIGHT TRIALS");
    expect(container.textContent).not.toContain("Resume your saved flight");
    expect(clickButton("FLY AGAIN").disabled).toBe(false);
  });
  it("shows unlocked and future destinations without fake Play buttons", () => {
    mount();
    clickButton("DESTINATIONS");
    expect(container.textContent).toContain("Venus");
    expect(container.textContent).toContain("COMING LATER");
    const locked = Array.from(container.querySelectorAll("button")).find((b) => b.textContent?.includes("LOCKED"));
    expect(locked?.disabled).toBe(true);
    clickButton("HOME");
    expect(container.textContent).toContain("START EARTH");
  });
  it("spends real local coins in the workshop and records purchased fuel packs", () => {
    mount();
    clickButton("ROCKET WORKSHOP");
    expect(container.textContent).toContain("250 coins");
    clickButton("BUY · 🪙 80");
    expect(container.textContent).toContain("170 coins");
    expect(container.textContent).toContain("Owned: 1");
    expect(window.localStorage.getItem("gigaorbit_web_pilot_v1")).toContain('"fuelCell":1');
    clickButton("BACK");
    clickButton("AWARDS & PRIZES");
    expect(container.textContent).toContain("Orbital Navigator");
    expect(container.textContent).toContain("fictional game rewards");
  });
  it("opens the tutorial and updates Explorer/Pilot handling controls", () => {
    mount();
    clickButton("HOW TO PLAY");
    expect(container.textContent).toContain("Pilot training academy");
    clickButton("BACK");
    clickButton("SETTINGS");
    clickButton("PILOT MODE");
    expect(container.textContent).toContain("Pilot handling selected");
  });
});
