#!/usr/bin/env bash
# Build reviewed Git commits for the EC2 architecture, without publishing them.
set -euo pipefail

if [ "$#" -ne 8 ]; then
  echo "Usage: $0 CAMPAIGN_REPO CAMPAIGN_COMMIT PROCESSOR_REPO PROCESSOR_COMMIT EMAIL_REPO EMAIL_COMMIT FRONTEND_REPO FRONTEND_COMMIT" >&2
  exit 2
fi

for command in git docker tar mktemp; do
  command -v "$command" >/dev/null || { echo "Missing command: $command" >&2; exit 1; }
done

build_root=$(mktemp -d "${TMPDIR:-/tmp}/queueify-image-build.XXXXXXXX")
trap 'rm -rf "$build_root"' EXIT

build_image() {
  local name=$1 repo=$2 revision=$3 commit context tag image_id
  if [[ ! "$revision" =~ ^[0-9a-f]{40}$ ]]; then
    echo "Use a full 40-character commit ID for $name." >&2
    exit 1
  fi
  commit=$(git -C "$repo" rev-parse --verify "${revision}^{commit}")
  [ "$commit" = "$revision" ] || { echo "Unexpected revision for $name." >&2; exit 1; }
  context="$build_root/$name"
  mkdir "$context"
  git -C "$repo" archive "$commit" | tar -x -C "$context"
  [ -f "$context/Dockerfile" ] || { echo "No Dockerfile for $name at $commit." >&2; exit 1; }
  tag="queueify-${name}:sha-${commit:0:12}"
  echo "Building $tag for linux/amd64 from $commit"
  docker buildx build --platform linux/amd64 --load --tag "$tag" "$context"
  image_id=$(docker image inspect --format '{{.Id}}' "$tag")
  printf 'Built %s as %s\n' "$tag" "$image_id"
}

build_image campaign "$1" "$2"
build_image processor "$3" "$4"
build_image email "$5" "$6"
build_image frontend "$7" "$8"
