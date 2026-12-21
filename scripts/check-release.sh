#!/usr/bin/env bash
set -eu

if [[ -z ${1:-} ]]; then
  echo "Укажите адрес приложения первым аргументом" >&2
  exit 2
fi

url="${1%/}/login"
for ((attempt = 1; attempt <= 12; attempt++)); do
  if status=$(curl -q --silent --show-error --fail --max-time 10 \
    --output /dev/null --write-out '%{http_code}' -- "$url") && [[ $status == 200 ]]; then
    echo "$url — HTTP 200"
    exit 0
  fi

  echo "Попытка $attempt/12 — $url, HTTP ${status:-000}" >&2
  if ((attempt < 12)); then
    sleep 5
  fi
done
exit 1
