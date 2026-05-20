#!/bin/bash
# ============================================================================
# test_camera.sh — Automated Gemini 335L camera verification
#
# Verifies:
#   - Camera node starts
#   - All expected topics are present
#   - Topic frequencies are stable
#   - TF tree is correct
#   - Image encoding is compatible with Isaac ROS
# ============================================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TIMEOUT=20   # seconds to wait for topics
PASS=0
FAIL=0

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

pass() { echo -e "${GREEN}[PASS]${NC} $1"; PASS=$((PASS+1)); }
fail() { echo -e "${RED}[FAIL]${NC} $1"; FAIL=$((FAIL+1)); }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
info() { echo -e " [INFO] $1"; }

echo "============================================"
echo " Gemini 335L Camera Integration Test"
echo "============================================"
echo ""

# -- Source environment -------------------------------------------------------
info "Sourcing ROS2 environment..."
source /opt/ros/humble/setup.bash 2>/dev/null || true
if [ -f install/setup.bash ]; then
    source install/setup.bash
fi

# -- Check if camera node is running ------------------------------------------
info "Waiting for camera topics (timeout: ${TIMEOUT}s)..."
START_TIME=$(date +%s)

declare -A REQUIRED_TOPICS=(
    ["color_image"]="/camera/color/image_raw"
    ["depth_image"]="/camera/depth/image_raw"
    ["left_ir_image"]="/camera/left_ir/image_raw"
    ["right_ir_image"]="/camera/right_ir/image_raw"
    ["color_info"]="/camera/color/camera_info"
    ["depth_info"]="/camera/depth/camera_info"
    ["left_ir_info"]="/camera/left_ir/camera_info"
    ["right_ir_info"]="/camera/right_ir/camera_info"
    ["points"]="/camera/depth/points"
    ["device_status"]="/camera/device_status"
)

declare -A OPTIONAL_TOPICS=(
    ["colored_points"]="/camera/depth_registered/points"
    ["gyro"]="/camera/gyro/sample"
    ["accel"]="/camera/accel/sample"
)

echo ""
echo "--- Required Topics ---"
for name in "${!REQUIRED_TOPICS[@]}"; do
    topic="${REQUIRED_TOPICS[$name]}"
    while true; do
        ELAPSED=$(($(date +%s) - START_TIME))
        if ros2 topic list 2>/dev/null | grep -q "^${topic}$"; then
            pass "${name}: ${topic}"
            break
        elif [ ${ELAPSED} -ge ${TIMEOUT} ]; then
            fail "${name}: ${topic} (not found after ${TIMEOUT}s)"
            break
        fi
        sleep 1
    done
done

echo ""
echo "--- Optional Topics ---"
for name in "${!OPTIONAL_TOPICS[@]}"; do
    topic="${OPTIONAL_TOPICS[$name]}"
    if ros2 topic list 2>/dev/null | grep -q "^${topic}$"; then
        pass "${name}: ${topic}"
    else
        warn "${name}: ${topic} (not published — may be disabled)"
    fi
done

# -- Check topic frequencies --------------------------------------------------
echo ""
echo "--- Topic Frequencies ---"
declare -A EXPECTED_HZ=(
    ["/camera/color/image_raw"]="~30"
    ["/camera/depth/image_raw"]="~30"
    ["/camera/left_ir/image_raw"]="~30"
    ["/camera/right_ir/image_raw"]="~30"
)

for topic in "${!EXPECTED_HZ[@]}"; do
    if ros2 topic list 2>/dev/null | grep -q "^${topic}$"; then
        HZ_OUT=$(timeout 3 ros2 topic hz "$topic" 2>/dev/null || true)
        if [ -n "$HZ_OUT" ]; then
            AVG_HZ=$(echo "$HZ_OUT" | grep "average rate:" | awk '{print $3}')
            if [ -n "$AVG_HZ" ]; then
                MIN_HZ=$(echo "$AVG_HZ 0.5" | awk '{print $1 * (1 - $2)}')
                if (( $(echo "$AVG_HZ > 15.0" | bc -l) )); then
                    pass "${topic}: ${AVG_HZ} Hz"
                else
                    fail "${topic}: ${AVG_HZ} Hz (expected ~30 Hz)"
                fi
            fi
        else
            warn "${topic}: no data received"
        fi
    fi
done

# -- Check image encoding (Isaac ROS compatibility) ---------------------------
echo ""
echo "--- Image Encoding (Isaac ROS compatibility) ---"
for topic in "/camera/left_ir/image_raw" "/camera/right_ir/image_raw"; do
    if ros2 topic list 2>/dev/null | grep -q "^${topic}$"; then
        ENCODING=$(timeout 2 ros2 topic echo "$topic" --once 2>/dev/null | grep "encoding:" | head -1 | awk '{print $2}' || echo "unknown")
        if [ "$ENCODING" = "mono8" ] || [ "$ENCODING" = "mono16" ]; then
            pass "${topic}: encoding=${ENCODING} (Isaac ROS compatible)"
        elif [ "$ENCODING" = "y8" ] || [ "$ENCODING" = "Y8" ]; then
            warn "${topic}: encoding=${ENCODING} (may need conversion to mono8 for Isaac ROS)"
        else
            fail "${topic}: encoding=${ENCODING} (compatibility unknown)"
        fi
    fi
done

for topic in "/camera/depth/image_raw"; do
    if ros2 topic list 2>/dev/null | grep -q "^${topic}$"; then
        ENCODING=$(timeout 2 ros2 topic echo "$topic" --once 2>/dev/null | grep "encoding:" | head -1 | awk '{print $2}' || echo "unknown")
        if [ "$ENCODING" = "16UC1" ] || [ "$ENCODING" = "mono16" ]; then
            pass "${topic}: encoding=${ENCODING} (Isaac ROS compatible)"
        else
            warn "${topic}: encoding=${ENCODING}"
        fi
    fi
done

# -- Check TF tree ------------------------------------------------------------
echo ""
echo "--- TF Tree ---"
TF_OUT=$(timeout 2 ros2 run tf2_tools view_frames 2>/dev/null || echo "")
if echo "$TF_OUT" | grep -q "camera_link"; then
    pass "camera_link found in TF tree"
else
    fail "camera_link NOT found in TF tree"
fi

if echo "$TF_OUT" | grep -q "camera_color_optical_frame"; then
    pass "camera_color_optical_frame found in TF tree"
else
    fail "camera_color_optical_frame NOT found in TF tree"
fi

if echo "$TF_OUT" | grep -q "camera_depth_optical_frame"; then
    pass "camera_depth_optical_frame found in TF tree"
else
    fail "camera_depth_optical_frame NOT found in TF tree"
fi

# -- Summary ------------------------------------------------------------------
echo ""
echo "============================================"
echo " RESULTS: ${PASS} passed, ${FAIL} failed"
echo "============================================"

if [ ${FAIL} -gt 0 ]; then
    exit 1
fi
exit 0
