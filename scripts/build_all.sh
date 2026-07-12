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
# Disable strict flags during source and for the remainder of the script.
# ROS2 setup scripts may contain commands returning non-zero or referencing
# unset variables (e.g., COLCON_TRACE).
set +eu
source /opt/ros/humble/setup.bash 2>/dev/null || true
source /workspaces/isaac_ros-dev/install/setup.bash 2>/dev/null || true

# ---- Clean if requested -----------------------------------------------------
if ${CLEAN_BUILD}; then
    echo "[build] Cleaning build artifacts..."
    rm -rf "${ROOT_DIR}/build" "${ROOT_DIR}/install" "${ROOT_DIR}/log" "${ROOT_DIR}/build_host" "${ROOT_DIR}/install_host"
fi

# ---- Colcon options ---------------------------------------------------------
COLCON_OPTS=(
    --base-paths "${ROOT_DIR}/src" "${ROOT_DIR}/src/drivers/camera_driver/OrbbecSDK_ROS2"
    --cmake-args
        "-DCMAKE_BUILD_TYPE=${BUILD_TYPE}"
        "-DCMAKE_CUDA_ARCHITECTURES=87"          # Jetson Orin SM
    --event-handlers console_direct+
    --parallel-workers 6
)

# Only add ccache if available (isaac_ros_dev image does not have it)
if command -v ccache &> /dev/null; then
    COLCON_OPTS+=(--cmake-args
        "-DCMAKE_C_COMPILER_LAUNCHER=ccache"
        "-DCMAKE_CXX_COMPILER_LAUNCHER=ccache"
        "-DCMAKE_CUDA_COMPILER_LAUNCHER=ccache"
    )
fi

# Extra cmake args from --no-gpu flag
if [[ ${#CMAKE_ARGS[@]} -gt 0 ]]; then
    COLCON_OPTS+=(--cmake-args "${CMAKE_ARGS[@]}")
fi

# ---- Package selection ------------------------------------------------------
if [ -n "${PACKAGES}" ]; then
    COLCON_OPTS+=("--packages-select" ${PACKAGES})
fi

# ---- Build ------------------------------------------------------------------
echo "[build] Starting colcon build..."

# Temporarily disable pipefail so we can capture colcon's exit code
# (tee always succeeds, so pipefail would otherwise mask colcon failures)
set +o pipefail
colcon build "${COLCON_OPTS[@]}" 2>&1 | tee "${ROOT_DIR}/data/logs/build_$(date +%Y%m%d_%H%M%S).log"
BUILD_EXIT=${PIPESTATUS[0]}
set -o pipefail

if [ ${BUILD_EXIT} -eq 0 ]; then
    echo "[build] SUCCESS"

    # Source the overlay
    if [ -f "${ROOT_DIR}/install/setup.bash" ]; then
        source "${ROOT_DIR}/install/setup.bash"
    fi

else
    echo "[build] FAILED (exit code ${BUILD_EXIT})"
    exit ${BUILD_EXIT}
fi

echo "================================================"
echo " Build complete."
echo "================================================"
