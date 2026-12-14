import { NextResponse } from "next/server";
import { MOBILE_LATEST_BUILD } from "@/lib/mobile/app-version";

/**
 * Public: tells the mobile app which build is the newest on Google Play, so an
 * older install can ask its user to update. It reveals nothing else.
 */
export function GET() {
  return NextResponse.json(
    { latestBuild: MOBILE_LATEST_BUILD },
    { headers: { "Cache-Control": "public, max-age=300" } },
  );
}
