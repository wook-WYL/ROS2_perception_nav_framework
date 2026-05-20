#!/bin/bash
# ============================================================================
# check_camera_topics.sh — Inspect Gemini 335L topic details
#
# Usage:
#   ./check_camera_topics.sh              # List all camera topics
#   ./check_camera_topics.sh color        # Echo color/image_raw
#   ./check_camera_topics.sh depth        # Echo depth/image_raw
#   ./check_camera_topics.sh points       # Echo depth/points
#   ./check_camera_topics.sh info         # Show all camera_info
# ============================================================================
set -e

source /opt/ros/humble/setup.bash 2>/dev/null || true

case "${1:-list}" in
    list)
        echo "=== All Camera Topics ==="
        ros2 topic list 2>/dev/null | grep "/camera/"
        ;;
    color)
        echo "=== Color Image ==="
        ros2 topic echo /camera/color/image_raw --once --field header 2>/dev/null
        echo "---"
        ros2 topic echo /camera/color/camera_info --once 2>/dev/null | head -30
        echo "Hz:"
        timeout 3 ros2 topic hz /camera/color/image_raw 2>/dev/null || true
        ;;
    depth)
        echo "=== Depth Image ==="
        ros2 topic echo /camera/depth/image_raw --once --field header 2>/dev/null
        echo "---"
        ros2 topic echo /camera/depth/camera_info --once 2>/dev/null | head -30
        echo "Hz:"
        timeout 3 ros2 topic hz /camera/depth/image_raw 2>/dev/null || true
        ;;
    ir)
        echo "=== Left IR ==="
        ros2 topic echo /camera/left_ir/image_raw --once --field header 2>/dev/null
        echo "Hz:"
        timeout 3 ros2 topic hz /camera/left_ir/image_raw 2>/dev/null || true
        echo ""
        echo "=== Right IR ==="
        ros2 topic echo /camera/right_ir/image_raw --once --field header 2>/dev/null
        echo "Hz:"
        timeout 3 ros2 topic hz /camera/right_ir/image_raw 2>/dev/null || true
        ;;
    points)
        echo "=== Point Cloud ==="
        ros2 topic echo /camera/depth/points --once --field header 2>/dev/null
        echo "Hz:"
        timeout 3 ros2 topic hz /camera/depth/points 2>/dev/null || true
        ;;
    info)
        echo "=== Camera Info ==="
        for t in color depth left_ir right_ir; do
            echo ""
            echo "--- /camera/${t}/camera_info ---"
            timeout 2 ros2 topic echo /camera/${t}/camera_info --once 2>/dev/null | head -25 || echo "(no data)"
        done
        ;;
    all)
        echo "=== All Camera Topics with Hz ==="
        for t in $(ros2 topic list 2>/dev/null | grep "/camera/"); do
            echo ""
            echo "--- ${t} ---"
            timeout 2 ros2 topic hz "$t" 2>/dev/null || echo "  (no data)"
        done
        ;;
    *)
        echo "Usage: $0 {list|color|depth|ir|points|info|all}"
        exit 1
        ;;
esac
