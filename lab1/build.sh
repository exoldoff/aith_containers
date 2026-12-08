#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 1 ]; then
  echo "Укажи путь к репозиторию Нейровыси: $0 /путь/к/репозиторию" >&2
  exit 1
fi

source_repo=$1
revision=c1923cc0342a8f8adf2ebdc1db8ac70bbe8bad3b
lab_dir=$(cd -- "$(dirname -- "$0")" && pwd)
context_dir=$(mktemp -d)
trap 'rm -rf -- "$context_dir"' EXIT

git -C "$source_repo" cat-file -e "$revision^{commit}"
source_files=(app.py config.py import_questions.py requirements.txt requirements-production.constraints.txt)
while IFS= read -r -d '' source_file; do
  case "$source_file" in
    *.py) source_files+=("$source_file") ;;
  esac
done < <(git -C "$source_repo" ls-tree -r --name-only -z "$revision" -- bot/ data/)

git -C "$source_repo" archive "$revision" -- "${source_files[@]}" | tar -x -C "$context_dir"
cp -- "$lab_dir/questions.csv" "$context_dir/questions.csv"

docker build -f "$lab_dir/Dockerfile.bad" -t neurovisya-lab1:bad "$context_dir"
docker build -f "$lab_dir/Dockerfile" -t neurovisya-lab1:good "$context_dir"
