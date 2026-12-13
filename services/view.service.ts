import crypto from "node:crypto";
import { redisClient } from "../database.ts";
import { uniqueProfileClicks } from "../main.ts";
import { UAParser } from "ua-parser-js";

export class ViewService {
  static async recordView(
    profileId: string,
    ip: string,
    userAgent: string | null,
  ) {
    const hash = this.hashIpAndProfileId(ip, profileId);
    const redisKey = `view_v2_${hash}`;

    const isNewView = await redisClient.set(redisKey, "1", {
      NX: true,
      EX: 86400,
    });

    if (isNewView === "OK") {
      let browser = null;
      if (userAgent) {
        const uaParser = new UAParser(userAgent);
        browser = uaParser.getBrowser().name ?? null;
      }
      if (browser != null) {
        uniqueProfileClicks.add(1, {
          agent: browser,
          agentFull: userAgent ?? "unknown",
        });
      }
    }
  }

  static hashIpAndProfileId(ip: string, profileId: string) {
    const salt = Deno.env.get("VIEWS_SALT");
    return crypto
      .createHash("sha256")
      .update(`${ip}-${profileId}-${salt}`)
      .digest("hex");
  }

  static async getViewsOfProfile(profileId: string): Promise<number> {
    const twentyFourHoursAgo = new Date(Date.now() - 24 * 60 * 60 * 1000);
    return viewsCount;
  }
}
