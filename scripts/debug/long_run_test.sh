#!/bin/bash
# ============================================================================
# long_run_test.sh — Extended Stability Endurance Test
#
# Runs the full system for an extended period with comprehensive monitoring.
# Designed for 1-hour runs with automatic failure detection and reporting.
#
# Usage:
#   ./scripts/debug/long_run_test.sh          # Default: 60 min
#   ./scripts/debug/long_run_test.sh 120      # Custom: 120 min
#   ./scripts/debug/long_run_test.sh 60 --nav # With Nav2 navigation goals
# ============================================================================
set -euo pipefail

DURATION_MIN="${1:-60}"
WITH_NAV="${2:-}"
OUTPUT_DIR="/tmp/long_run_$(date +%Y%m%d_%H%M%S)"
mkdir -p "$OUTPUT_DIR"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log() { echo "[$(date +%H:%M:%S)] $*" | tee -a "$OUTPUT_DIR/test.log"; }
pass() { echo -e "${GREEN}[PASS]${NC} $*" | tee -a "$OUTPUT_DIR/test.log"; }
fail() { echo -e "${RED}[FAIL]${NC} $*" | tee -a "$OUTPUT_DIR/test.log"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $*" | tee -a "$OUTPUT_DIR/test.log"; }

cleanup() {
    log "=== Test interrupted, saving data ==="
    generate_report
    exit 0
}
trap cleanup INT TERM

# -- Metric collectors --------------------------------------------------------
declare -A METRICS
METRICS=(
    [crashes]=0
    [tracking_lost]=0
    [tf_dropouts]=0
    [lifecycle_failures]=0
    [oom_events]=0
    [nav_goal_failures]=0
)

# Memory samples for trend analysis
MEMORY_SAMPLES=()
CPU_SAMPLES=()

collect_metrics() {
    local minute=$1

    # Memory trend
    MEM_AVAIL=$(free -m | grep "Mem:" | awk '{print $7}')
    MEMORY_SAMPLES+=("$minute:$MEM_AVAIL")

    # CPU trend
    CPU_IDLE=$(top -bn1 | grep "Cpu" | awk '{print $8}' | cut -d'%' -f1 || echo "0")
    CPU_USED=$(echo "100 - ${CPU_IDLE:-0}" | bc -l 2>/dev/null || echo "0")
    CPU_SAMPLES+=("$minute:$CPU_USED")

    # VSLAM status
    VSLAM_OK=$(docker exec ros2_mapping bash -c "source /opt/ros/humble/setup.bash && timeout 5 ros2 topic echo /visual_slam/status --once 2>&1" 2>/dev/null | grep -c "TRACKING" || echo "0")
    if [ "${VSLAM_OK:-0}" -eq 0 ]; then
        METRICS[tracking_lost]=$((METRICS[tracking_lost] + 1))
    fi

    # TF rate
    TF_RATE=$(docker exec ros2_mapping bash -c "source /opt/ros/humble/setup.bash && timeout 5 ros2 topic hz /tf 2>&1" 2>/dev/null | grep "average rate" | awk '{print int($3)}' || echo "0")
    if [ "${TF_RATE:-0}" -eq 0 ]; then
        METRICS[tf_dropouts]=$((METRICS[tf_dropouts] + 1))
    fi

    # Nvblox rate
    NVBLOX_RATE=$(docker exec ros2_mapping bash -c "source /opt/ros/humble/setup.bash && timeout 5 ros2 topic hz /nvblox_node/static_occupancy_grid 2>&1" 2>/dev/null | grep "average rate" | awk '{print int($3)}' || echo "0")

    # Resource snapshot
    {
        echo "=== Minute $minute ==="
        echo "Memory available: ${MEM_AVAIL}MB"
        echo "CPU used: ${CPU_USED}%"
        echo "TF rate: ${TF_RATE:-0} Hz"
        echo "Nvblox rate: ${NVBLOX_RATE:-0} Hz"
        echo "VSLAM tracking: $([ "${VSLAM_OK:-0}" -gt 0 ] && echo "OK" || echo "LOST")"
        echo ""
    } >> "$OUTPUT_DIR/metrics.log"

    # Docker stats snapshot
    docker stats --no-stream >> "$OUTPUT_DIR/docker_stats.log" 2>/dev/null || true
}

# -- Nav2 goal injection (optional) -------------------------------------------
send_nav_goal() {
    if [ "$WITH_NAV" != "--nav" ]; then
        return
    fi

    # Random goal within 3m radius
    local x=$(awk "BEGIN {printf \"%.2f\", $((RANDOM % 600 - 300)) / 100.0}")
    local y=$(awk "BEGIN {printf \"%.2f\", $((RANDOM % 600 - 300)) / 100.0}")

    docker exec ros2_mapping bash -c "source /opt/ros/humble/setup.bash && \
        ros2 action send_goal /navigate_to_pose nav2_msgs/action/NavigateToPose \
        \"{pose: {header: {frame_id: 'map'}, pose: {position: {x: $x, y: $y, z: 0.0}, orientation: {w: 1.0}}}}\" \
        --feedback 2>&1" 2>/dev/null || METRICS[nav_goal_failures]=$((METRICS[nav_goal_failures] + 1))
}

# -- Report generator ---------------------------------------------------------
generate_report() {
    local report="$OUTPUT_DIR/final_report.md"
    local end_time=$(date)

    cat > "$report" << EOF
# Long-Run Test Report

**Date**: $end_time
**Duration**: ${DURATION_MIN} minutes (target)
**Navigation**: $([ "$WITH_NAV" = "--nav" ] && echo "Enabled" || echo "Disabled")

## Results Summary

| Metric | Value | Status |
|--------|-------|--------|
| Crashes | ${METRICS[crashes]} | $([ ${METRICS[crashes]} -eq 0 ] && echo "PASS" || echo "FAIL") |
| VSLAM Tracking Losses | ${METRICS[tracking_lost]} | $([ ${METRICS[tracking_lost]} -eq 0 ] && echo "PASS" || echo "FAIL") |
| TF Dropouts | ${METRICS[tf_dropouts]} | $([ ${METRICS[tf_dropouts]} -le 2 ] && echo "PASS" || echo "FAIL") |
| Lifecycle Failures | ${METRICS[lifecycle_failures]} | $([ ${METRICS[lifecycle_failures]} -eq 0 ] && echo "PASS" || echo "FAIL") |
| OOM Events | ${METRICS[oom_events]} | $([ ${METRICS[oom_events]} -eq 0 ] && echo "PASS" || echo "FAIL") |
| Nav Goal Failures | ${METRICS[nav_goal_failures]} | N/A |

## Memory Trend
\`\`\`
EOF

    for sample in "${MEMORY_SAMPLES[@]}"; do
        echo "Minute ${sample%:*}: ${sample#*:}MB available" >> "$report"
    done

    cat >> "$report" << EOF
\`\`\`

## CPU Trend
\`\`\`
EOF

    for sample in "${CPU_SAMPLES[@]}"; do
        echo "Minute ${sample%:*}: ${sample#*:}%" >> "$report"
    done

    echo '```' >> "$report"

    log "Report generated: $report"
}

# -- Main test loop -----------------------------------------------------------
log "============================================"
log " Long-Run Endurance Test — ${DURATION_MIN} minutes"
log "============================================"
log " Output: $OUTPUT_DIR"
log " Start: $(date)"
log ""

START_TIME=$(date +%s)
END_TIME=$((START_TIME + DURATION_MIN * 60))
MINUTE=0

while [ "$(date +%s)" -lt "$END_TIME" ]; do
    MINUTE=$((MINUTE + 1))
    ELAPSED=$(( $(date +%s) - START_TIME ))
    ELAPSED_MIN=$(( ELAPSED / 60 ))
    REMAINING=$(( DURATION_MIN - ELAPSED_MIN ))

    log "Minute $MINUTE/$DURATION_MIN (${REMAINING}m remaining)"

    collect_metrics "$MINUTE"

    # Every 5 minutes, inject a nav goal if enabled
    if [ $((MINUTE % 5)) -eq 0 ] && [ "$WITH_NAV" = "--nav" ]; then
        send_nav_goal
        log "Nav goal sent"
    fi

    # Check for container death
    if ! docker ps --format '{{.Names}}' | grep -q "ros2_mapping"; then
        METRICS[crashes]=$((METRICS[crashes] + 1))
        fail "CRASH: ros2_mapping container died at minute $MINUTE"
    fi

    # Check for OOM
    if dmesg 2>/dev/null | tail -20 | grep -q "Out of memory"; then
        METRICS[oom_events]=$((METRICS[oom_events] + 1))
        fail "OOM event at minute $MINUTE"
    fi

    sleep 60
done

log ""
log "============================================"
log " LONG-RUN TEST COMPLETE"
log "============================================"
generate_report

# Final verdict
if [ "${METRICS[crashes]}" -eq 0 ] && [ "${METRICS[tracking_lost]}" -eq 0 ] && [ "${METRICS[oom_events]}" -eq 0 ]; then
    pass "ENDURANCE TEST PASSED — ${DURATION_MIN} minutes stable"
else
    fail "ENDURANCE TEST FAILED"
fi
