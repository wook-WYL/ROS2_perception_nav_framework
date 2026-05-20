#!/bin/bash
# ============================================================================
# check_camera_tf.sh — Validate Gemini 335L TF tree
#
# Usage:
#   ./check_camera_tf.sh                  # View full TF tree
#   ./check_camera_tf.sh frames           # List all frames
#   ./check_camera_tf.sh echo             # Echo camera_link transforms
# ============================================================================
set -e

source /opt/ros/humble/setup.bash 2>/dev/null || true

case "${1:-tree}" in
    tree)
        echo "=== Generating TF Tree PDF ==="
        ros2 run tf2_tools view_frames 2>/dev/null
        if [ -f frames.pdf ]; then
            echo "TF tree saved to frames.pdf"
        fi
        echo ""
        echo "=== TF Frame List ==="
        ros2 run tf2_tools view_frames 2>/dev/null | grep -E "Frame|->"
        ;;
    frames)
        echo "=== All TF Frames ==="
        timeout 3 ros2 run tf2_ros tf2_echo camera_link camera_color_optical_frame 2>/dev/null || true
        ;;
    echo)
        echo "=== camera_link -> camera_color_optical_frame ==="
        timeout 2 ros2 run tf2_ros tf2_echo camera_link camera_color_optical_frame 2>/dev/null || echo "(no data)"

        echo ""
        echo "=== camera_link -> camera_depth_optical_frame ==="
        timeout 2 ros2 run tf2_ros tf2_echo camera_link camera_depth_optical_frame 2>/dev/null || echo "(no data)"

        echo ""
        echo "=== camera_link -> camera_left_ir_optical_frame ==="
        timeout 2 ros2 run tf2_ros tf2_echo camera_link camera_left_ir_optical_frame 2>/dev/null || echo "(no data)"

        echo ""
        echo "=== base_link -> camera_link ==="
        timeout 2 ros2 run tf2_ros tf2_echo base_link camera_link 2>/dev/null || echo "(no data)"
        ;;
    check)
        echo "=== TF Validation ==="
        PASS=0; FAIL=0

        for pair in "base_link:camera_link" \
                    "camera_link:camera_color_frame" \
                    "camera_link:camera_depth_frame" \
                    "camera_link:camera_left_ir_frame" \
                    "camera_link:camera_right_ir_frame"; do
            frame1="${pair%%:*}"
            frame2="${pair##*:}"
            if timeout 2 ros2 run tf2_ros tf2_echo "$frame1" "$frame2" > /dev/null 2>&1; then
                echo "[PASS] ${frame1} -> ${frame2}"
                PASS=$((PASS+1))
            else
                echo "[FAIL] ${frame1} -> ${frame2}"
                FAIL=$((FAIL+1))
            fi
        done
        echo ""
        echo "Results: ${PASS} passed, ${FAIL} failed"
        [ ${FAIL} -gt 0 ] && exit 1 || exit 0
        ;;
    *)
        echo "Usage: $0 {tree|frames|echo|check}"
        exit 1
        ;;
esac
