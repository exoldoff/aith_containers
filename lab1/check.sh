#!/usr/bin/env bash
set -euo pipefail

lab_dir=$(cd -- "$(dirname -- "$0")" && pwd)

check_image() (
  image=$1
  expected_uid=$2
  volume=$(docker volume create)
  trap 'docker volume rm "$volume" >/dev/null' EXIT
  mount="type=volume,source=$volume,target=/state"

  printf '\n%s\n' "$image"
  uid=$(docker run --rm --network none "$image" id -u)
  test "$uid" = "$expected_uid"
  printf 'UID процесса: %s\n' "$uid"
  docker run --rm --network none --mount "$mount" "$image" python import_questions.py
  docker run --rm -i --network none --mount "$mount" "$image" python - write < "$lab_dir/verify.py"
  docker run --rm -i --network none --mount "$mount" "$image" python - read < "$lab_dir/verify.py"
)

check_image neurovisya-lab1:bad 0
check_image neurovisya-lab1:good 10001
