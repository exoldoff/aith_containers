#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 1 ]; then
  echo "Укажи путь к репозиторию Нейровыси: $0 /путь/к/Нейровысе" >&2
  exit 1
fi

lab_dir=$(cd -- "$(dirname -- "$0")" && pwd)
project=neurovisya-lab2-check-$$
override=$(mktemp)
export NEUROVISYA_DB_PORT=0
compose_args=(-p "$project" -f "$lab_dir/docker-compose.yml" -f "$override")

cat > "$override" <<'YAML'
services:
  bot:
    env_file: !override [.env]
    command: ["python", "/app/lab_verify.py", "write"]
    volumes:
      - ../lab1/verify.py:/app/lab_verify.py:ro
YAML

compose() {
  docker compose "${compose_args[@]}" "$@"
}

cleanup() {
  compose down --volumes
  rm -f -- "$override"
}
trap cleanup EXIT

if ! "$lab_dir/compose.sh" "$1" "${compose_args[@]}" up -d --build || ! compose wait bot; then
  compose logs db init bot
  exit 1
fi

compose ps -a
compose logs --no-log-prefix init bot
db_container=$(compose ps -q db)
limits=$(docker inspect --format '{{.HostConfig.NanoCpus}} {{.HostConfig.Memory}}' "$db_container")
test "$limits" = '1000000000 536870912'
echo 'Лимиты PostgreSQL: 1 CPU, 512 МиБ'

compose up -d --no-deps --force-recreate --wait --wait-timeout 60 db
compose run --rm -T --no-deps bot python /app/lab_verify.py read
