type LockableOrientation = ScreenOrientation & { lock?: (mode: "landscape") => Promise<void> };

// Call from the launch or resume gesture so Android Chrome can enter fullscreen.
export function requestFlightLandscape(element: HTMLElement): () => void {
  const orientation: LockableOrientation | undefined = window.screen.orientation;
  if (typeof orientation?.lock !== "function" || !window.matchMedia?.("(orientation: portrait) and (pointer: coarse)").matches) {
    return () => undefined;
  }

  let ended = false;
  let enteredFullscreen = false;
  let locked = false;
  const leave = () => {
    if (locked) {
      orientation.unlock();
      locked = false;
    }
    if (enteredFullscreen && document.fullscreenElement === element) {
      enteredFullscreen = false;
      void document.exitFullscreen().catch(() => undefined);
    }
  };
  const lock = async (): Promise<boolean> => {
    try {
      await orientation.lock?.("landscape");
      locked = true;
      return true;
    } catch {
      return false;
    }
  };
  const request = async () => {
    try {
      const standalone = window.matchMedia("(display-mode: standalone)").matches;
      if (standalone || document.fullscreenElement) {
        // Installed games and existing fullscreen sessions may accept the lock directly.
        await lock();
      } else if (document.fullscreenEnabled && typeof element.requestFullscreen === "function") {
        await element.requestFullscreen();
        enteredFullscreen = true;
        if (!ended && !await lock()) leave();
      } else {
        await lock();
      }
    } catch {
      // The CSS cockpit stays playable when the browser declines fullscreen or landscape.
    } finally {
      if (ended) leave();
    }
  };
  void request();
  return () => { ended = true; leave(); };
}
