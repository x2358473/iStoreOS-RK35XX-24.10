#!/bin/bash
set -euo pipefail

TARGET="${1:-}"
if [ "$TARGET" != "360t7" ] && [ "$TARGET" != "panther-x2" ]; then
  echo "Usage: $0 <360t7|panther-x2>"
  echo ""
  echo "Optional environment variables:"
  echo "  BUILD_ROOT=/opt/istoreos-build   Persistent build directory"
  echo "  IMAGE_NAME=istoreos-builder:22.04"
  echo "  JOBS=4                           make -jN (safe default for 16G host)"
  echo "  CPUS=5                           Docker --cpus limit"
  echo "  MEM_LIMIT=6g                     Docker --memory limit"
  echo "  REPO_BRANCH=istoreos-24.10       iStoreOS branch"
  echo "  PROFILE=minimal|full             360t7 build profile (default: minimal)"
  echo "  UPDATE=0                         Set 1 to pull latest iStoreOS source & feeds"
  echo "  CLEAN=0                          Set 1 to run make clean before compiling"
  echo "  NO_PULL=0                        Set 1 to skip git pull on config repo"
  exit 1
fi

BUILD_ROOT="${BUILD_ROOT:-/opt/istoreos-build}"
IMAGE_NAME="${IMAGE_NAME:-istoreos-builder:22.04}"
JOBS="${JOBS:-4}"
CPUS="${CPUS:-5}"
MEM_LIMIT="${MEM_LIMIT:-6g}"
REPO_BRANCH="${REPO_BRANCH:-istoreos-24.10}"
PROFILE="${PROFILE:-}"
if [ "$TARGET" = "360t7" ] && [ -z "$PROFILE" ]; then
  PROFILE="minimal"
fi
UPDATE="${UPDATE:-0}"
CLEAN="${CLEAN:-0}"
NO_PULL="${NO_PULL:-0}"

REPO_DIR="${BUILD_ROOT}/repo"
if [ "$NO_PULL" != "1" ] && [ -d "${REPO_DIR}/.git" ]; then
  echo "Updating config repository (${REPO_DIR})..."
  git -C "$REPO_DIR" pull --ff-only
fi

mkdir -p "${BUILD_ROOT}/dl" "${BUILD_ROOT}/ccache" "${BUILD_ROOT}/out" "${BUILD_ROOT}/work-${TARGET}"
chown -R 1000:1000 "${BUILD_ROOT}/dl" "${BUILD_ROOT}/ccache" "${BUILD_ROOT}/out" "${BUILD_ROOT}/work-${TARGET}"

if ! docker image inspect "$IMAGE_NAME" >/dev/null 2>&1; then
  echo "Building Docker image ${IMAGE_NAME}..."
  if ! docker build -t "$IMAGE_NAME" "${REPO_DIR}/docker"; then
    echo "Retrying with daocloud mirror..."
    docker build --build-arg BASE_IMAGE=docker.m.daocloud.io/library/ubuntu:22.04 -t "$IMAGE_NAME" "${REPO_DIR}/docker"
  fi
fi

chmod +x "${REPO_DIR}/docker/inner-build.sh"

PROXY_ARGS=()
for var in HTTP_PROXY HTTPS_PROXY ALL_PROXY NO_PROXY http_proxy https_proxy all_proxy no_proxy; do
  if [ -n "${!var:-}" ]; then
    PROXY_ARGS+=(-e "${var}=${!var}")
  fi
done

exec docker run --rm \
  --name "istoreos-build-${TARGET}" \
  --add-host=host.docker.internal:host-gateway \
  --cpus="${CPUS}" \
  --memory="${MEM_LIMIT}" \
  --memory-swap="${MEM_LIMIT}" \
  -v "${BUILD_ROOT}:/workspace" \
  "${PROXY_ARGS[@]}" \
  -e TARGET="${TARGET}" \
  -e PROFILE="${PROFILE}" \
  -e REPO_BRANCH="${REPO_BRANCH}" \
  -e JOBS="${JOBS}" \
  -e UPDATE="${UPDATE}" \
  -e CLEAN="${CLEAN}" \
  "$IMAGE_NAME" \
  /workspace/repo/docker/inner-build.sh
