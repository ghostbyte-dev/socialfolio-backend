FROM denoland/deno:2.9.9

WORKDIR /app

# 1. Cache dependencies first so code edits don't trigger full re-downloads
COPY deno.json deno.lock* ./
RUN deno install --entrypoint main.ts || true

# 2. Copy application files (exclude .env and .git via .dockerignore)
COPY . .
RUN deno cache main.ts && chown -R deno:deno /app

# 3. Drop root privileges
USER deno

EXPOSE 8000

# Replace -A with explicit permissions if possible (e.g. --allow-net --allow-env --allow-read --allow-write=/app/public)
CMD ["run", "--unstable-otel", "-A", "main.ts"]
