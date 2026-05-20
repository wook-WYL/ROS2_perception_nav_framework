#!/bin/bash
# ============================================================================
# Colcon Build Script — builds all packages with GPU-aware flags
# Run INSIDE the Docker container.
#
# Usage: bash scripts/build_all.sh [--clean] [--release]
# ============================================================================
set -euo pipefail

ROOT_DIR="/workspaces/ros2_framework"
cd "${ROOT_DIR}"

# ---- Parse arguments -------------------------------------------------------
CLEAN_BUILD=false
BUILD_TYPE=RelWithDebInfo
CMAKE_ARGS=()
PACKAGES=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --clean)    CLEAN_BUILD=true; shift ;;
        --release)  BUILD_TYPE=Release;  shift ;;
        --debug)    BUILD_TYPE=Debug;    shift ;;
        --packages) PACKAGES="$2";       shift 2 ;;
        --no-gpu)   CMAKE_ARGS+=("-DUSE_CUDA=OFF"); shift ;;
        *) echo "Unknown: $1"; exit 1 ;;
    esac
done

echo "================================================"
echo " Colcon Build"
echo " Build type: ${BUILD_TYPE}"
echo " Clean:      ${CLEAN_BUILD}"
echo "================================================"

# ---- Source ROS2 ------------------------------------------------------------
source /opt/ros/humble/setup.bash 2>/dev/null || true
source /workspaces/isaac_ros-dev/install/setup.bash 2>/dev/null || true

# ---- Clean if requested -----------------------------------------------------
if ${CLEAN_BUILD}; then
    echo "[build] Cleaning build artifacts..."
    rm -rf "${ROOT_DIR}/build" "${ROOT_DIR}/install" "${ROOT_DIR}/log"
fi

# ---- Colcon options ---------------------------------------------------------
COLCON_OPTS=(
    --base-paths "${ROOT_DIR}/src"
    --cmake-args
        "-DCMAKE_BUILD_TYPE=${BUILD_TYPE}"
        "-DCMAKE_CUDA_ARCHITECTURES=87"          # Jetson Orin SM
        "-DCMAKE_C_COMPILER_LAUNCHER=ccache"
        "-DCMAKE_CXX_COMPILER_LAUNCHER=ccache"
        "-DCMAKE_CUDA_COMPILER_LAUNCHER=ccache"
        ${CMAKE_ARGS[@]+"${CMAKE_ARGS[@]}"}
    --mixin "jetson-nano" # or create custom mixin
    --event-handlers console_direct+
    --parallel-workers 6
    --symlink-install
)

# ---- Package selection ------------------------------------------------------
if [ -n "${PACKAGES}" ]; then
    COLCON_OPTS+=("--packages-select" ${PACKAGES})
fi

# ---- Build ------------------------------------------------------------------
echo "[build] Starting colcon build..."

colcon build "${COLCON_OPTS[@]}" 2>&1 | tee "${ROOT_DIR}/data/logs/build_$(date +%Y%m%d_%H%M%S).log"

BUILD_EXIT=${PIPESTATUS[0]}

if [ ${BUILD_EXIT} -eq 0 ]; then
    echo "[build] SUCCESS"

    # Source the overlay
    if [ -f "${ROOT_DIR}/install/setup.bash" ]; then
        source "${ROOT_DIR}/install/setup.bash"
    fi

    # ---- Run tests if requested ---------------------------------------------
    if ${CLEAN_BUILD}; then
        echo "[build] Running unit tests..."
        colcon test --base-paths "${ROOT_DIR}/src" \
                    --event-handlers console_direct+ \
                    --return-code-on-test-failure || echo "[build] Some tests failed (non-fatal in dev)"
    fi
else
    echo "[build] FAILED (exit code ${BUILD_EXIT})"
    exit ${BUILD_EXIT}
fi

echo "================================================"
echo " Build complete."
echo "================================================"
