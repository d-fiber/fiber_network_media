#!/usr/bin/env bash
set -euo pipefail

for tag in "$@"; do
  name="${tag%-v*}"
  version="${tag##*-v}"
  if curl -fsS "https://pub.dev/api/packages/$name/versions/$version" > /dev/null 2>&1; then
    echo "$name $version is already on pub.dev."
    continue
  fi

  git tag "$tag"
  git push origin "$tag"
  gh workflow run publish.yml --ref "$tag"

  run=""
  for _ in $(seq 1 30); do
    run="$(gh run list --workflow publish.yml --branch "$tag" --limit 1 --json databaseId --jq '.[0].databaseId // empty')"
    [[ -n "$run" ]] && break
    sleep 10
  done
  if [[ -z "$run" ]]; then
    echo "The publication of $tag did not start." >&2
    exit 1
  fi
  gh run watch "$run" --exit-status
done
