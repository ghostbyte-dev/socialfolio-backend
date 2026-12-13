#!/usr/bin/env bash
# Exit immediately on error (-e), undefined variable (-u), or pipe failure (-o pipefail)
set -euo pipefail

PROJECT_DIR="/srv/socialfolio-backend"
BACKUP_DIR="/srv/socialfolio-backup"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")

MONGO_BACKUP_FILE="$BACKUP_DIR/mongo_$TIMESTAMP.archive.gz"
PUBLIC_BACKUP_FILE="$BACKUP_DIR/public_$TIMESTAMP.tar.gz"
ENV_BACKUP_FILE="$BACKUP_DIR/env_$TIMESTAMP.bak"

mkdir -p "$BACKUP_DIR"

# Load and export environment variables safely
set -a
source "$PROJECT_DIR/production.env"
set +a

echo "[$TIMESTAMP] Starting backup..."

# 1. Stream mongodump directly to host (avoids docker cp and hides password from `ps`)
/usr/bin/docker exec -i \
  -e MONGO_USER="$MONGO_INITDB_ROOT_USERNAME" \
  -e MONGO_PASS="$MONGO_INITDB_ROOT_PASSWORD" \
  socialfolio-mongo-db sh -c 'mongodump --username "$MONGO_USER" --password "$MONGO_PASS" --authenticationDatabase admin --db socialfolio --gzip --archive' \
  >"$MONGO_BACKUP_FILE"

# Verify the dump isn't empty (e.g., failed auth producing a 0-byte file)
if [ ! -s "$MONGO_BACKUP_FILE" ]; then
  echo "ERROR: MongoDB backup file is empty! Aborting." >&2
  rm -f "$MONGO_BACKUP_FILE"
  exit 1
fi

# 2. Backup public assets and environment file
tar -czf "$PUBLIC_BACKUP_FILE" -C "$PROJECT_DIR/public" .
cp "$PROJECT_DIR/production.env" "$ENV_BACKUP_FILE"

echo "Backup completed successfully:"
echo "  - MongoDB: $MONGO_BACKUP_FILE ($(du -h "$MONGO_BACKUP_FILE" | cut -f1))"
echo "  - Public:  $PUBLIC_BACKUP_FILE ($(du -h "$PUBLIC_BACKUP_FILE" | cut -f1))"

# 3. Clean up old backups ONLY after new ones succeed
find "$BACKUP_DIR" -type f -mtime +14 -delete
echo "Old backups (>14 days) cleaned up."
