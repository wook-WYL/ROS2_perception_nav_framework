#!/bin/bash
# ============================================================================
# CI Build Script — run on Jetson or x86_64 CI runner
# ============================================================================
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT_DIR}"

echo "[CI] Building ros2_framework:dev..."
docker build -f docker/Dockerfile.base -t ros2_framework:base .
docker build -f docker/Dockerfile.dev -t ros2_framework:dev .

echo "[CI] Starting colcon build..."
docker compose -f docker/docker-compose.yml run --rm robot-shell \
  bash -c "/workspaces/ros2_framework/scripts/build_all.sh --release"

echo "[CI] Running tests..."
docker compose -f docker/docker-compose.yml run --rm robot-shell \
  bash -c "cd /workspaces/ros2_framework && colcon test --base-paths src && colcon test-result --verbose"

echo "[CI] Done."
