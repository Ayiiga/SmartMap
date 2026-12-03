import { NextResponse } from "next/server";
import { FLEET } from "@/lib/gigaorbit/fleet";

export const dynamic = "force-dynamic";
export function GET() {
  return NextResponse.json({
    app: "GigaOrbit",
    release: "landscape-fleet-2026-12-03",
    playable: true,
    workshop: true,
    fleetSize: FLEET.length,
    flightOrientation: "landscape",
    virtualAwards: true,
    entry: "/gigaorbit/play",
    note: "Version identifies this source build, not a certified public deployment.",
  }, { headers: { "Cache-Control": "no-store, max-age=0, must-revalidate" } });
}
