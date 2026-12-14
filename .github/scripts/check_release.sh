#!/usr/bin/env bash
set -euo pipefail

base_ref="$1"
shift
packages=("$@")

version_of() {
  sed -n 's/^version:[[:space:]]*\([^[:space:]]*\).*/\1/p' | head -n 1
}

name_of() {
  sed -n 's/^name:[[:space:]]*\([^[:space:]]*\).*/\1/p' "$1/pubspec.yaml" | head -n 1
}

has_base=true
if [[ -z "$base_ref" || "$base_ref" =~ ^0+$ ]] || ! git rev-parse --verify --quiet "$base_ref^{commit}" > /dev/null; then
  has_base=false
fi

releases=()
for folder in "${packages[@]}"; do
  name="$(name_of "$folder")"
  current="$(version_of < "$folder/pubspec.yaml")"
  if [[ -z "$name" || -z "$current" ]]; then
    echo "$folder/pubspec.yaml has no name or no version." >&2
    exit 1
  fi

  if [[ "$has_base" == false ]]; then
    echo "$name: no previous commit to compare with, the first version is published by hand."
    continue
  fi

  previous=""
  if git cat-file -e "$base_ref:$folder/pubspec.yaml" 2>/dev/null; then
    previous="$(git show "$base_ref:$folder/pubspec.yaml" | version_of)"
  fi

  if [[ "$current" == "$previous" ]]; then
    echo "$name: version unchanged ($current), nothing to release."
    continue
  fi

  if [[ -n "$previous" ]]; then
    highest="$(printf '%s\n%s\n' "$previous" "$current" | sort -V | tail -n 1)"
    if [[ "$highest" != "$current" ]]; then
      echo "$name: the version goes back from $previous to $current." >&2
      exit 1
    fi
  fi

  changelog="$folder/CHANGELOG.md"
  first_heading="$(grep -m 1 '^## ' "$changelog" || true)"
  if [[ "$first_heading" != "## $current" ]]; then
    echo "$changelog must start with '## $current', found '${first_heading:-nothing}'." >&2
    exit 1
  fi

  entries="$(awk -v heading="## $current" '
    $0 == heading { inside = 1; next }
    inside && /^## / { exit }
    inside && /^[*-] [^[:space:]]/ { count++ }
    END { print count + 0 }
  ' "$changelog")"
  if [[ "$entries" -eq 0 ]]; then
    echo "The '## $current' section of $changelog lists no change." >&2
    exit 1
  fi

  echo "$name: release ${previous:-first version} -> $current, $entries change(s) in $changelog."
  releases+=("$name-v$current")
done

echo "tags=${releases[*]:-}" >> "${GITHUB_OUTPUT:-/dev/null}"
