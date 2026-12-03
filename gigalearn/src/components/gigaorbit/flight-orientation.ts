type LockableOrientation = ScreenOrientation & { lock?: (mode: "landscape") => Promise<void> };

// Enter browser fullscreen from the launch or resume gesture, even if the screen is already sideways.
export function requestFlightLandscape(element: HTMLElement): () => void {
  const media = window.matchMedia?.bind(window);
  if (!media?.("(pointer: coarse)").matches) return () => undefined;

  const orientation: LockableOrientation | undefined = window.screen.orientation;
  let ended = false;
  let enteredFullscreen = false;
  let locked = false;

  const leave = () => {
    if (locked) {
      locked = false;
      try { orientation?.unlock(); } catch { /* The document may no longer be active. */ }
    }
    if (enteredFullscreen && document.fullscreenElement === element) {
      enteredFullscreen = false;
      void document.exitFullscreen().catch(() => undefined);
    }
  };

  const request = async () => {
    const alreadyFullscreen = document.fullscreenElement || media("(display-mode: fullscreen)").matches;
    if (!alreadyFullscreen && document.fullscreenEnabled && typeof element.requestFullscreen === "function") {
      try {
        await element.requestFullscreen();
        enteredFullscreen = true;
      } catch { /* Fullscreen can be blocked by the browser. */ }
    }
    if (!ended && typeof orientation?.lock === "function") {
      try {
        await orientation.lock("landscape");
        locked = true;
      } catch { /* Keep fullscreen; the CSS cockpit handles portrait viewports. */ }
    }
    if (ended) leave();
  };

  void request();
  return () => { ended = true; leave(); };
}
