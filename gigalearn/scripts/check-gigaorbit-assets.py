"""Release contract for GigaOrbit user-provided artwork and playable source.
The page is client rendered: verify image references in game components, not only page.tsx.
These source checks do NOT substitute for touch/browser playtesting.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ASSET_DIR = ROOT / "public" / "gigaorbit"
PAGE = ROOT / "src" / "app" / "gigaorbit" / "page.tsx"
GAME = ROOT / "src" / "components" / "gigaorbit" / "game.tsx"
SCENE = ROOT / "src" / "components" / "gigaorbit" / "scene.tsx"
ENGINE = ROOT / "src" / "lib" / "gigaorbit" / "engine.ts"
AUDIO = ROOT / "src" / "components" / "gigaorbit" / "flight-audio.tsx"

ASSETS = {
    "gigaorbit-icon.webp", "launch-cockpit.webp", "mission-overview.webp",
    "mission-flow.webp", "earth-orbit.webp", "astronaut-eva.webp",
    "launch-rocket.webp", "lunar-rover.webp",
}

FLIGHT_ART = {
    "flight-astronaut", "flight-capsule", "flight-earth", "flight-lander",
    "flight-launch", "flight-rocket", "approach-moon", "approach-mars",
    "surface-moon", "surface-mars", "flight-rover",
    "flight-rocket-atlas", "flight-rocket-heavy", "flight-rocket-reusable",
}
SOUNDS = {"flight-cabin.mp3", "flight-engine.mp3", "flight-score.mp3"}

for file in (PAGE, GAME, SCENE, ENGINE, AUDIO):
    assert file.is_file(), f"Missing GigaOrbit source: {file.relative_to(ROOT)}"
sources = "\n".join(path.read_text(encoding="utf-8") for path in (PAGE, GAME, SCENE, ENGINE))
game = GAME.read_text(encoding="utf-8")
engine = ENGINE.read_text(encoding="utf-8")
scene = SCENE.read_text(encoding="utf-8")
page = PAGE.read_text(encoding="utf-8")

for name in sorted(ASSETS | {name + ".webp" for name in FLIGHT_ART}):
    asset = ASSET_DIR / name
    assert asset.is_file(), f"Missing uploaded image: {name}"
    body = asset.read_bytes()
    assert (10_000 if name in ASSETS else 2_000) < len(body) < 5_000_000, f"Invalid image size for {name}"
    assert body[:4] == b"RIFF" and body[8:12] == b"WEBP", f"Not a WebP binary: {name}"
    if name in {"launch-rocket.webp", "astronaut-eva.webp"}:
        assert f"/gigaorbit/{name}" in sources, f"Image not wired into playable game: {name}"

for token in ("GigaOrbitGame", "from \"@/components/gigaorbit/game\""):
    assert token in page, token
for token in ("flight-astronaut", "flight-lander", "flight-capsule", "approach-", "surface-", "sampleTarget"):
    assert token in scene, f"Photographic flight scene element missing: {token}"
assert "<Canvas" not in scene and "@react-three" not in scene
for name in sorted(SOUNDS):
    audio = ASSET_DIR / name
    assert audio.is_file() and audio.stat().st_size > 1000, f"Missing bundled track: {name}"
    assert f"/gigaorbit/{name}" in AUDIO.read_text(encoding="utf-8"), f"Track not connected: {name}"
for token in ('onPointerDown', 'onPointerMove', 'performInteract', 'performAction', 'continueSaved', 'syncPaused', 'localStorage', 'GigaOrbitScene mission='):
    assert token in game, f"Playable controller or save action missing: {token}"
for token in ('function advance(', 'function interact(', 'function award(', 'function restoreMission(', 'SAMPLE_POINTS'):
    assert token in engine, f"Mission gameplay logic missing: {token}"

redirect_block = (ROOT / "next.config.ts").read_text(encoding="utf-8").split("async redirects()", 1)[1].split("images:", 1)[0]
assert "gigaorbit" not in redirect_block, "Playable route is redirected away"
PLAY = ROOT / "src" / "app" / "gigaorbit" / "play" / "page.tsx"
VERSION = ROOT / "src" / "app" / "gigaorbit" / "version" / "route.ts"
ECONOMY = ROOT / "src" / "lib" / "gigaorbit" / "economy.ts"
for extra in (PLAY, VERSION, ECONOMY):
    assert extra.is_file(), f"Missing playable route/economy/release diagnostic: {extra}"
shop_source = ECONOMY.read_text(encoding="utf-8")
for token in ("buyItem(", "applyConsumable(", "claimAward(", "recordCrash(", "fuelCell", "repairKit", "tank", "armor", "suit"):
    assert token in shop_source, f"Purchase/equipment system missing: {token}"
for token in ("ROCKET WORKSHOP", "AWARDS & PRIZES", "REFUEL +35", "REPAIR +35", "applyConsumable("):
    assert token in game, f"Actual in-game economy control missing: {token}"
assert "GigaOrbitGame" in PLAY.read_text(encoding="utf-8")
assert 'flightOrientation: "landscape"' in VERSION.read_text(encoding="utf-8")
print("PASS: photographic artwork, local sound, touch controls, save, shop, awards and release diagnostic")
print("NOT VERIFIED: Android physical touchscreen, browser rendering, actual frame rates or Vercel live deployment")
