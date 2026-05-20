#!/bin/bash
# ============================================================================
# visualize_camera.sh — Launch RViz2 with pre-configured view for Gemini 335L
#
# Usage:
#   ./visualize_camera.sh                 # Default view
#   ./visualize_camera.sh depth           # Depth + point cloud
#   ./visualize_camera.sh stereo          # Stereo IR pair
# ============================================================================
set -e

source /opt/ros/humble/setup.bash 2>/dev/null || true

MODE="${1:-default}"

echo "============================================"
echo " Gemini 335L RViz Visualization"
echo " Mode: ${MODE}"
echo "============================================"

case "${MODE}" in
    default)
        echo ""
        echo "Recommended RViz setup:"
        echo ""
        echo "  Display panels to add:"
        echo "  1. 'By topic' → /camera/color/image_raw        (RGB)"
        echo "  2. 'By topic' → /camera/depth/image_raw        (Depth map)"
        echo "  3. 'By topic' → /camera/depth/points           (PointCloud2)"
        echo "  4. 'TF'                                         (Frames)"
        echo "  5. 'By topic' → /camera/left_ir/image_raw      (Left IR)"
        echo "  6. 'By topic' → /camera/right_ir/image_raw     (Right IR)"
        echo ""
        echo "  Global Options → Fixed Frame: camera_link"
        echo ""

        # Launch RViz
        ros2 run rviz2 rviz2 -d /dev/null 2>/dev/null &
        RVIZ_PID=$!
        echo "RViz started (PID: ${RVIZ_PID})"
        echo "Manually add displays using the 'By topic' tab."
        echo "Press Ctrl+C to stop."
        wait ${RVIZ_PID}
        ;;
    depth)
        echo "Launching depth-focused RViz..."
        ros2 run rviz2 rviz2 2>/dev/null || true
        ;;
    stereo)
        echo "Launching stereo-focused RViz..."
        ros2 run rviz2 rviz2 2>/dev/null || true
        ;;
    *)
        echo "Usage: $0 {default|depth|stereo}"
        exit 1
        ;;
esac
