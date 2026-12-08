#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -lt 2 ]; then
  echo "Использование: $0 /путь/к/Нейровысе up -d --build" >&2
  exit 1
fi

source_repo=$1
shift
revision=c1923cc0342a8f8adf2ebdc1db8ac70bbe8bad3b
lab_dir=$(cd -- "$(dirname -- "$0")" && pwd)
context_dir=$(mktemp -d "$lab_dir/.source.XXXXXX")
trap 'rm -rf -- "$context_dir"' EXIT

git -C "$source_repo" cat-file -e "$revision^{commit}"
source_files=(app.py config.py import_questions.py requirements.txt requirements-production.constraints.txt alembic.ini)
while IFS= read -r -d '' source_file; do
  case "$source_file" in
    *.py) source_files+=("$source_file") ;;
  esac
done < <(git -C "$source_repo" ls-tree -r --name-only -z "$revision" -- bot/ data/ migrations/)

git -C "$source_repo" archive "$revision" -- "${source_files[@]}" | tar -x -C "$context_dir"
cp -- "$lab_dir/../lab1/questions.csv" "$context_dir/questions.csv"

NEUROVISYA_SOURCE=${context_dir##*/} docker compose --project-directory "$lab_dir" "$@"
