import type { Metadata } from "next";
import GigaOrbitGame from "@/components/gigaorbit/game";

export const metadata: Metadata = {
  title: { absolute: "GigaOrbit: Beyond Earth | Offline Space Game" },
  description: "Launch ten rockets, land on the Moon and Mars and beat your flight records in GigaOrbit, an offline space game by Giga3 AI.",
  openGraph: {
    title: "GigaOrbit: Beyond Earth",
    description: "An offline space game by Giga3 AI.",
    images: [{ url: "/gigaorbit/mission-control-icon-512.png", width: 512, height: 512, alt: "A rocket orbiting an illuminated blue planet" }],
  },
};

export default function HomePage() {
  return <GigaOrbitGame />;
}
