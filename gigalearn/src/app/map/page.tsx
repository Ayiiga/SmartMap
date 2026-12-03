import type { Metadata } from "next";
import MapHome from "@/components/smart-map/map-home";

export const metadata: Metadata = {
  title: "Smart Map | Maps, Navigation and Safety",
  description: "Explore places, routes and public safety tools with Smart Map.",
};

export default function MapPage() {
  return <MapHome />;
}
