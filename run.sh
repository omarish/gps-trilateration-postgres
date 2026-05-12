#!/usr/bin/env bash
# Run any of the example SQL files against the dockerized PostGIS instance.
# Usage: ./run.sh sql/02_2d_trilateration.sql
set -euo pipefail

if [ $# -lt 1 ]; then
  echo "usage: $0 <sql-file>"
  echo "example: $0 sql/02_2d_trilateration.sql"
  exit 1
fi

docker compose exec -T postgis psql -U gps -d gps -f - < "$1"
