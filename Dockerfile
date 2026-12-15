FROM denoland/deno:2.9.9

WORKDIR /app

# 1. Cache dependencies first so code edits don't trigger full re-downloads
COPY deno.json deno.lock* ./
RUN deno install --entrypoint main.ts || true

# 2. Copy application files (exclude .env and .git via .dockerignore)
COPY . .

# 3. Cache main entrypoint + bcrypt's dynamic worker, and fix ownership for /app and /deno-dir
RUN deno cache main.ts https://deno.land/x/bcrypt@v0.4.1/src/worker.ts \
  && chown -R deno:deno /app /deno-dir

# 4. Drop root privileges
USER deno

EXPOSE 8000

CMD ["run", "--unstable-otel", "-A", "main.ts"]
