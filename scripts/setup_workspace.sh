#!/bin/bash
# ============================================================================
# Workspace Initialization Script
# Run ONCE on host machine to set up the full development environment.
#
# Usage: bash scripts/setup_workspace.sh
# ============================================================================
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT_DIR}"

echo "================================================"
echo " ROS2 Research Framework — Workspace Setup"
echo " Target: Jetson Orin NX / ROS2 Humble"
echo "================================================"

# ---- 1. Check prerequisites -------------------------------------------------
echo "[1/8] Checking prerequisites..."

command -v docker >/dev/null 2>&1 || { echo "ERROR: docker required"; exit 1; }
command -v git >/dev/null 2>&1 || { echo "ERROR: git required"; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "ERROR: python3 required"; exit 1; }

echo "  docker:  $(docker --version | head -1)"
echo "  git:     $(git --version | head -1)"
echo "  python3: $(python3 --version)"

# ---- 2. Create data directories ---------------------------------------------
echo "[2/8] Creating data directories..."
mkdir -p "${ROOT_DIR}/data/bags"
mkdir -p "${ROOT_DIR}/data/logs"
mkdir -p "${ROOT_DIR}/data/maps"
mkdir -p "${ROOT_DIR}/data/calibrations"
mkdir -p "${ROOT_DIR}/notebooks"

# ---- 3. Copy DDS config from template ---------------------------------------
echo "[3/8] Setting up DDS configuration..."
mkdir -p "${ROOT_DIR}/config/environment"
if [ ! -f "${ROOT_DIR}/config/environment/fastdds.xml" ]; then
    cp "${ROOT_DIR}/docker/configs/dds/fastdds.xml" \
       "${ROOT_DIR}/config/environment/fastdds.xml"
    echo "  Default Fast-DDS config created."
fi

# ---- 4. Create .env from template -------------------------------------------
echo "[4/8] Setting up environment..."
if [ ! -f "${ROOT_DIR}/docker/.env.local" ]; then
    cp "${ROOT_DIR}/docker/.env" "${ROOT_DIR}/docker/.env.local"
    echo "  docker/.env.local created — customize for your robot."
fi

# ---- 5. Allow X11 passthrough -----------------------------------------------
echo "[5/8] Configuring X11 for Docker..."
if command -v xhost >/dev/null 2>&1; then
    xhost +local:root >/dev/null 2>&1 || true
    echo "  xhost configured"
fi

# ---- 6. Pull required Docker images -----------------------------------------
echo "[6/8] Checking Docker images..."
if docker images | grep -q "ros2_framework"; then
    echo "  ros2_framework images found."
else
    echo "  Building ros2_framework:base image (this may take ~10min)..."
    docker build -f "${ROOT_DIR}/docker/Dockerfile.base" \
                 -t ros2_framework:base "${ROOT_DIR}"
    echo "  Building ros2_framework:dev image..."
    docker build -f "${ROOT_DIR}/docker/Dockerfile.dev" \
                 -t ros2_framework:dev "${ROOT_DIR}"
fi

# ---- 7. Write ~/.bashrc extension for ROS2 ----------------------------------
echo "[7/8] Adding ROS2 shortcut to host ~/.bashrc..."
BASHRC_APPEND="
# --- ROS2 Framework Aliases ---
alias ros2-framework='cd ${ROOT_DIR} && docker compose -f docker/docker-compose.yml exec robot-shell bash'
alias ros2-build='docker compose -f ${ROOT_DIR}/docker/docker-compose.yml exec robot-shell bash -c \"/workspaces/ros2_framework/scripts/build_all.sh\"'
alias ros2-test='docker compose -f ${ROOT_DIR}/docker/docker-compose.yml exec robot-shell bash -c \"colcon test --base-paths /workspaces/ros2_framework/src\"'
alias ros2-up='docker compose -f ${ROOT_DIR}/docker/docker-compose.yml up -d robot-shell'
alias ros2-down='docker compose -f ${ROOT_DIR}/docker/docker-compose.yml down'
"
if ! grep -q "ROS2 Framework Aliases" ~/.bashrc 2>/dev/null; then
    echo "${BASHRC_APPEND}" >> ~/.bashrc
    echo "  Host ~/.bashrc updated."
else
    echo "  Host ~/.bashrc already has framework aliases."
fi

# ---- 8. Summary -------------------------------------------------------------
echo "[8/8] Setup complete!"
echo ""
echo "  Next steps:"
echo "    source ~/.bashrc"
echo "    ros2-up                    # Start dev container"
echo "    ros2-framework             # Enter container shell"
echo "    ros2-build                 # Build all packages"
echo ""
echo "  Service profiles:"
echo "    docker compose -f docker/docker-compose.yml --profile dev up"
echo "    docker compose -f docker/docker-compose.yml --profile slam up"
echo "    docker compose -f docker/docker-compose.yml --profile all up"
echo "================================================"
