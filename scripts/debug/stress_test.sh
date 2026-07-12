#!/bin/bash
# ============================================================================
# stress_test.sh — System Stress Test
#
# Runs the system under load and monitors stability for a configurable duration.
# Usage:
#   ./scripts/debug/stress_test.sh 10   # 10-minute test
#   ./scripts/debug/stress_test.sh 30   # 30-minute test
#   ./scripts/debug/stress_test.sh 60   # 1-hour test
# ============================================================================
set -euo pipefail

DURATION_MIN="${1:-10}"
OUTPUT_DIR="${2:-/tmp/stress_test_$(date +%Y%m%d_%H%M%S)}"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

mkdir -p "$OUTPUT_DIR"
LOG_FILE="$OUTPUT_DIR/stress_test.log"

log() { echo "[$(date +%H:%M:%S)] $*" | tee -a "$LOG_FILE"; }
pass() { echo -e "${GREEN}[PASS]${NC} $*" | tee -a "$LOG_FILE"; }
fail() { echo -e "${RED}[FAIL]${NC} $*" | tee -a "$LOG_FILE"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $*" | tee -a "$LOG_FILE"; }

cleanup() {
    log "Test interrupted. Saving partial results to $OUTPUT_DIR"
    log "--- Test Summary ---"
    log "Duration: ${ELAPSED_MIN}m (target: ${DURATION_MIN}m)"
    log "Crashes: $CRASH_COUNT"
    log "VSLAM tracking losses: $TRACKING_LOST"
    log "TF dropouts: $TF_DROPOUT"
    log "Lifecycle failures: $LIFECYCLE_FAILURES"
    log "Results saved to: $OUTPUT_DIR"
    exit 0
}

trap cleanup INT TERM

log "============================================"
log " System Stress Test — ${DURATION_MIN} minute(s)"
log "============================================"
log " Output: $OUTPUT_DIR"
log " Start: $(date)"
log ""

# -- Metrics ------------------------------------------------------------------
CRASH_COUNT=0
TRACKING_LOST=0
TF_DROPOUT=0
LIFECYCLE_FAILURES=0
SAMPLE_INTERVAL=15  # seconds between samples

START_TIME=$(date +%s)
END_TIME=$((START_TIME + DURATION_MIN * 60))
SAMPLE=0

# -- Resource sampling --------------------------------------------------------
sample_resources() {
    local SAMPLE_DIR="$OUTPUT_DIR/samples"
    mkdir -p "$SAMPLE_DIR"

    # Memory
    free -m > "$SAMPLE_DIR/mem_${SAMPLE}.txt"

    # CPU
    top -bn1 -o %CPU | head -15 > "$SAMPLE_DIR/top_${SAMPLE}.txt"

    # Docker stats
    docker stats --no-stream > "$SAMPLE_DIR/docker_${SAMPLE}.txt" 2>/dev/null || true

    # GPU (if available)
    nvidia-smi > "$SAMPLE_DIR/gpu_${SAMPLE}.txt" 2>/dev/null || true
}

# -- ROS2 checks (inside container) -------------------------------------------
check_ros2() {
    local result=0

    # Check VSLAM tracking status
    VSLAM_STATUS=$(docker exec ros2_mapping bash -c "source /opt/ros/humble/setup.bash && timeout 5 ros2 topic echo /visual_slam/status --once 2>&1" 2>/dev/null || echo "ERROR")
    if echo "$VSLAM_STATUS" | grep -qi "lost"; then
        TRACKING_LOST=$((TRACKING_LOST + 1))
        fail "VSLAM tracking LOST"
        result=1
    fi

    # Check TF
    TF_COUNT=$(docker exec ros2_mapping bash -c "source /opt/ros/humble/setup.bash && timeout 5 ros2 topic hz /tf 2>&1" 2>/dev/null | grep "average rate" | awk '{print int($3)}' || echo "0")
    if [ "${TF_COUNT:-0}" -eq 0 ]; then
        TF_DROPOUT=$((TF_DROPOUT + 1))
        fail "TF not publishing"
        result=1
    fi

    # Check key topics exist
    KEY_TOPICS=(
        "/visual_slam/tracking/odometry"
        "/nvblox_node/static_occupancy_grid"
        "/tf"
    )
    for topic in "${KEY_TOPICS[@]}"; do
        if ! docker exec ros2_mapping bash -c "source /opt/ros/humble/setup.bash && ros2 topic list 2>&1" 2>/dev/null | grep -q "^${topic}$"; then
            fail "Topic disappeared: $topic"
            result=1
        fi
    done

    # Check container alive
    if ! docker ps --format '{{.Names}}' | grep -q "ros2_mapping"; then
        CRASH_COUNT=$((CRASH_COUNT + 1))
        fail "ros2_mapping container CRASHED"
        result=2
    fi

    return $result
}

# -- Nav2 checks (if running) -------------------------------------------------
check_nav2() {
    NAV2_ACTIVE=$(docker exec ros2_mapping bash -c "source /opt/ros/humble/setup.bash && ros2 lifecycle get /controller_server 2>&1" 2>/dev/null | grep "active" || true)
    if [ -z "$NAV2_ACTIVE" ]; then
        # Nav2 not in ros2_mapping container — check if separate container running
        if docker ps --format '{{.Names}}' | grep -q "ros2_nav2"; then
            docker exec ros2_nav2 bash -c "source /opt/ros/humble/setup.bash && ros2 lifecycle get /controller_server 2>&1" 2>/dev/null || warn "Cannot check Nav2 lifecycle"
        fi
    fi
}

# -- Main test loop -----------------------------------------------------------
log "Starting monitoring loop (sampling every ${SAMPLE_INTERVAL}s)..."
log ""

while [ "$(date +%s)" -lt "$END_TIME" ]; do
    SAMPLE=$((SAMPLE + 1))
    ELAPSED=$(( $(date +%s) - START_TIME ))
    ELAPSED_MIN=$(( ELAPSED / 60 ))
    REMAINING=$(( DURATION_MIN * 60 - ELAPSED ))
    REMAINING_MIN=$(( REMAINING / 60 ))

    echo ""
    echo -e "${BLUE}=== Sample #$SAMPLE | +${ELAPSED_MIN}m | ${REMAINING_MIN}m remaining ===${NC}" | tee -a "$LOG_FILE"

    # Sample resources
    sample_resources
    log "Resources sampled"

    # Check ROS2 health
    if check_ros2; then
        pass "ROS2 health OK"
    fi

    # Check Nav2
    check_nav2

    # Check for OOM
    if dmesg 2>/dev/null | tail -5 | grep -q "Out of memory"; then
        fail "OOM event detected!"
        CRASH_COUNT=$((CRASH_COUNT + 1))
    fi

    # Log running totals
    log "Crashes: $CRASH_COUNT | TrackingLost: $TRACKING_LOST | TFDropouts: $TF_DROPOUT | LifecycleFailures: $LIFECYCLE_FAILURES"

    sleep "$SAMPLE_INTERVAL"
done

# -- Final report -------------------------------------------------------------
ELAPSED_TOTAL=$(( $(date +%s) - START_TIME ))
ELAPSED_MIN=$(( ELAPSED_TOTAL / 60 ))

echo ""
log "============================================"
log " STRESS TEST COMPLETE"
log "============================================"
log " Duration: ${ELAPSED_MIN}m (target: ${DURATION_MIN}m)"
log " Crashes: $CRASH_COUNT"
log " VSLAM tracking losses: $TRACKING_LOST"
log " TF dropouts: $TF_DROPOUT"
log " Lifecycle failures: $LIFECYCLE_FAILURES"
log " End time: $(date)"
log ""

# Pass/fail determination
PASS=true
if [ "$CRASH_COUNT" -gt 0 ]; then
    fail "FAIL: $CRASH_COUNT crash(es) detected"
    PASS=false
fi
if [ "$TRACKING_LOST" -gt 0 ]; then
    fail "FAIL: $TRACKING_LOST VSLAM tracking loss(es)"
    PASS=false
fi
if [ "$TF_DROPOUT" -gt $((DURATION_MIN / 5)) ]; then
    fail "FAIL: $TF_DROPOUT TF dropout events (> $((DURATION_MIN / 5)) threshold)"
    PASS=false
fi

if $PASS; then
    pass "STRESS TEST PASSED — System stable for ${ELAPSED_MIN} minutes"
else
    fail "STRESS TEST FAILED — See $OUTPUT_DIR for details"
fi

log ""
log "Results: $OUTPUT_DIR"
log "============================================"
