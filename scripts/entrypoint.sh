#!/bin/sh
# Seed the pinned profile plugins into the persistent data volume on first start.
set -eu

DATA_DIR="${SUNRISE_DATA:-/srv/sunrise/data}"
mkdir -p "$DATA_DIR" "$DATA_DIR/sunrise-mods"

if [ -d /opt/sunrise/seed/sunrise-mods ] && [ -z "$(ls -A "$DATA_DIR/sunrise-mods" 2>/dev/null | head -c 1)" ]; then
  cp -a /opt/sunrise/seed/sunrise-mods/. "$DATA_DIR/sunrise-mods/"
fi

if [ ! -f "$DATA_DIR/catalog.json" ] && [ -f /opt/sunrise/seed/catalog.json ]; then
  cp /opt/sunrise/seed/catalog.json "$DATA_DIR/catalog.json"
fi

if [ ! -f "$DATA_DIR/sunrise-mods.txt" ] && [ -f /opt/sunrise/seed/sunrise-mods.txt ]; then
  cp /opt/sunrise/seed/sunrise-mods.txt "$DATA_DIR/sunrise-mods.txt"
fi

exec "$@"
