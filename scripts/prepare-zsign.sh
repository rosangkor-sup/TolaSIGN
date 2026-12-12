#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
patch="$(pwd)/scripts/zsign-signing.patch"
revision=c4ba9da4283031c07efa03bce42c4b8602d22e73
checkout=.dependencies/Zsign

if [[ -d "$checkout/.git" ]]; then
  actual="$(git -C "$checkout" rev-parse HEAD)"
  if [[ "$actual" == "$revision" ]] && git -C "$checkout" apply --reverse --check "$patch" 2>/dev/null; then
    exit 0
  fi
  if [[ "$actual" == "$revision" ]] && git -C "$checkout" apply --check "$patch" 2>/dev/null; then
    git -C "$checkout" apply "$patch"
    exit 0
  fi
  echo "The managed zsign checkout has local changes or an unexpected revision at $checkout." >&2
  exit 1
fi

mkdir -p .dependencies
staging="$(mktemp -d .dependencies/zsign.XXXXXX)"
trap 'rm -rf -- "$staging"' EXIT
git -C "$staging" init -q
git -C "$staging" fetch -q --depth 1 https://github.com/khcrysalis/Zsign-Package "$revision"
git -C "$staging" checkout -q --detach FETCH_HEAD
git -C "$staging" apply "$patch"
mv "$staging" "$checkout"
