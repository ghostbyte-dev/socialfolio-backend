import { redisClient } from "../../database.ts";
import { ApodData } from "../../types/widgetdata.types.ts";
import { WidgetDataService } from "./widgetdata.service.ts";

const CACHE_APOD_KEY = "apod";
const APOD_API_URL = "https://science.nasa.gov/wp-json/wp/v2/apod-basic/";

interface NasaApodBasicResponse {
  date: string;
  post_id: number;
  title: string;
  permalink: string;
  media_type: "image" | "video" | string;
  explanation: string;
  credit?: string;
  copyright?: string;
  alt?: string;
  url: string;
  hdurl?: string;
  basic_html?: string;
  basic_html_url?: string;
}

export class ApodService implements WidgetDataService<null, ApodData> {
  async fetchData(): Promise<ApodData> {
    const cacheKey = this.getCacheKey();
    const cachedData = await redisClient.get(cacheKey);

    if (cachedData) {
      return JSON.parse(cachedData) as ApodData;
    }

    const token = Deno.env.get("APOD_TOKEN") ?? "DEMO_KEY";
    const endpoint = new URL(APOD_API_URL);
    endpoint.searchParams.set("api_key", token);

    const res = await fetch(endpoint);

    if (!res.ok) {
      throw new Error(`NASA APOD API failed: ${res.status} ${res.statusText}`);
    }

    const raw = (await res.json()) as
      | NasaApodBasicResponse[]
      | NasaApodBasicResponse;

    const latest = Array.isArray(raw) ? raw[0] : raw;

    if (!latest) {
      throw new Error("NASA APOD API returned no entries");
    }

    const imageUrl = latest.hdurl ?? "https://assets.science.nasa.gov/content/dam/science/cds/apod/apod/2026/december/dragon_egg.jpg";

    const apodData: ApodData = {
      url: imageUrl,
    };

    await redisClient.setEx(
      cacheKey,
      14400,
      JSON.stringify(apodData),
    );

    return apodData;
  }

  private getCacheKey(): string {
    const dateStr = new Date().toISOString().split("T")[0];
    return `${CACHE_APOD_KEY}:${dateStr}`;
  }
}
