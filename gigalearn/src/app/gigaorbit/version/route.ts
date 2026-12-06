import { NextResponse } from "next/server";
import { ORBIT_RELEASE } from "@/lib/gigaorbit/offline-release";
import { FLEET } from "@/lib/gigaorbit/fleet";

export const dynamic = "force-dynamic";
export function GET() {
  return NextResponse.json({
    app: "GigaOrbit",
    release: ORBIT_RELEASE,
    playable: true,
    renderer: "photographic-2d",
    cameraZoom: true,
    localFlightAudio: true,
    workshop: true,
    fleetSize: FLEET.length,
    flightOrientation: "landscape",
    automaticLandscape: true,
    installedDisplay: "fullscreen",
    rotatedCockpitFallback: true,
    virtualAwards: true,
    entry: "/",
    offlineAfterInitialDownload: true,
    flightTrials: 3,
    note: "Version identifies this source build, not a certified public deployment.",
  }, { headers: { "Cache-Control": "no-store, max-age=0, must-revalidate" } });
}
