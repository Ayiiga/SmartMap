import { afterEach, describe, expect, it, vi } from "vitest";
import { requestFlightLandscape } from "./flight-orientation";

function setup({ installed = false, rejectLock = false, supportsLock = true } = {}) {
  const element = document.createElement("main");
  const lock = vi.fn(async () => { if (rejectLock) throw new Error("Rotation denied"); });
  const unlock = vi.fn();
  const request = vi.fn(async () => { fullscreen = element; });
  const exit = vi.fn(async () => { fullscreen = null; });
  let fullscreen: HTMLElement | null = null;
  vi.stubGlobal("matchMedia", (query: string) => ({
    matches: query === "(pointer: coarse)" || (installed && query === "(display-mode: fullscreen)"),
  }));
  vi.stubGlobal("screen", { orientation: { lock: supportsLock ? lock : undefined, unlock } });
  vi.stubGlobal("document", {
    get fullscreenElement() { return fullscreen; },
    fullscreenEnabled: true,
    exitFullscreen: exit,
  });
  element.requestFullscreen = request;
  return { element, lock, unlock, request, exit };
}

afterEach(() => vi.unstubAllGlobals());

describe("GigaOrbit mobile fullscreen", () => {
  it("requests fullscreen from the launch tap when the mobile viewport is already landscape", async () => {
    const { element, lock, unlock, request, exit } = setup();
    const leave = requestFlightLandscape(element);
    expect(request).toHaveBeenCalledOnce();
    await vi.waitFor(() => expect(lock).toHaveBeenCalledWith("landscape"));
    leave();
    expect(unlock).toHaveBeenCalledOnce();
    expect(exit).toHaveBeenCalledOnce();
  });

  it("keeps fullscreen open when the orientation lock rejects", async () => {
    const { element, lock, exit } = setup({ rejectLock: true });
    const leave = requestFlightLandscape(element);
    await vi.waitFor(() => expect(lock).toHaveBeenCalledWith("landscape"));
    expect(exit).not.toHaveBeenCalled();
    leave();
    expect(exit).toHaveBeenCalledOnce();
  });

  it("requests fullscreen when the browser has no orientation lock", async () => {
    const { element, request, exit } = setup({ supportsLock: false });
    const leave = requestFlightLandscape(element);
    expect(request).toHaveBeenCalledOnce();
    leave();
    await vi.waitFor(() => expect(exit).toHaveBeenCalledOnce());
  });

  it("leaves the installed app's launch fullscreen in place when returning to the menu", async () => {
    const { element, request, lock, exit } = setup({ installed: true });
    const leave = requestFlightLandscape(element);
    expect(request).not.toHaveBeenCalled();
    expect(lock).toHaveBeenCalledWith("landscape");
    leave();
    await Promise.resolve();
    expect(exit).not.toHaveBeenCalled();
  });
});
