#!/usr/bin/env bash
set -euo pipefail

BACKUP_DIR="/srv/socialfolio_backup"
PROJECT_DIR="/srv/socialfolio-backend"

if [ $# -lt 1 ]; then
  echo "Usage: $0 <mongo_backup_file> [public_backup_file]"
  echo "Example: $0 mongo_20261213_030000.archive.gz public_20261213_030000.tar.gz"
  exit 1
fi

# Allow passing either just the filename (inside $BACKUP_DIR) or a full/relative path
resolve_path() {
  local file="$1"
  if [ -f "$file" ]; then
    echo "$file"
  elif [ -f "$BACKUP_DIR/$file" ]; then
    echo "$BACKUP_DIR/$file"
  else
    echo ""
  fi
}

MONGO_BACKUP_PATH=$(resolve_path "$1")
if [ -z "$MONGO_BACKUP_PATH" ]; then
  echo "ERROR: MongoDB backup file '$1' not found (checked current path and $BACKUP_DIR)." >&2
  exit 1
fi

PUBLIC_BACKUP_PATH=""
if [ -n "${2:-}" ]; then
  PUBLIC_BACKUP_PATH=$(resolve_path "$2")
  if [ -z "$PUBLIC_BACKUP_PATH" ]; then
    echo "ERROR: Public backup file '$2' not found (checked current path and $BACKUP_DIR)." >&2
    exit 1
  fi
fi

# Load environment variables safely using full path
set -a
source "$PROJECT_DIR/production.env"
set +a

# Safety confirmation prompt (bypass with --yes as 3rd arg if automating)
if [ "${3:-}" != "--yes" ]; then
  echo "WARNING: This will OVERWRITE the 'socialfolio' MongoDB database using:"
  echo "  -> $MONGO_BACKUP_PATH"
  if [ -n "$PUBLIC_BACKUP_PATH" ]; then
    echo "  -> And REPLACE $PROJECT_DIR/public using: $PUBLIC_BACKUP_PATH"
  fi
  read -r -p "Type 'RESTORE' to continue: " CONFIRM
  if [ "$CONFIRM" != "RESTORE" ]; then
    echo "Restore aborted."
    exit 1
  fi
fi

echo "Restoring MongoDB from $MONGO_BACKUP_PATH..."

# Stream archive directly via stdin; --drop replaces existing collections cleanly without manual dropDatabase()
/usr/bin/docker exec -i \
  -e MONGO_USER="$MONGO_INITDB_ROOT_USERNAME" \
  -e MONGO_PASS="$MONGO_INITDB_ROOT_PASSWORD" \
  socialfolio-mongo-db sh -c 'mongorestore --username "$MONGO_USER" --password "$MONGO_PASS" --authenticationDatabase admin --nsInclude="socialfolio.*" --drop --gzip --archive' \
  <"$MONGO_BACKUP_PATH"

echo "MongoDB restore completed."

if [ -n "$PUBLIC_BACKUP_PATH" ]; then
  echo "Restoring public folder from $PUBLIC_BACKUP_PATH..."
  mkdir -p "$PROJECT_DIR/public"
  # Clear existing files so orphaned post-backup uploads don't remain
  find "$PROJECT_DIR/public" -mindepth 1 -delete
  tar -xzf "$PUBLIC_BACKUP_PATH" -C "$PROJECT_DIR/public"
  echo "Public folder restore completed."
fi

echo "Restore process completed successfully."
