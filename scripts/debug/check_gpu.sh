#!/bin/bash
# ============================================================================
# check_gpu.sh — GPU/CPU/Memory/Thermal Health Check
#
# Checks: GPU utilization, CPU load, memory pressure, thermal status.
# Usage:
#   ./scripts/debug/check_gpu.sh
#   ./scripts/debug/check_gpu.sh --watch   # Continuous monitoring (every 5s)
# ============================================================================
set -euo pipefail

MODE="${1:---once}"
INTERVAL="${2:-5}"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

pass() { echo -e "${GREEN}[PASS]${NC} $*"; }
fail() { echo -e "${RED}[FAIL]${NC} $*"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $*"; }

check_once() {
    echo "============================================"
    echo " GPU / CPU / Memory / Thermal Check"
    echo "============================================"
    echo " Time: $(date)"
    echo ""

    # -- 1. Memory ----------------------------------------------------------------
    echo "--- Memory ---"
    free -h | head -3

    MEM_AVAIL=$(free -m | grep "Mem:" | awk '{print $7}')
    if [ "$MEM_AVAIL" -lt 1000 ]; then
        fail "Available memory: ${MEM_AVAIL}MB (< 1GB — OOM risk)"
    elif [ "$MEM_AVAIL" -lt 3000 ]; then
        warn "Available memory: ${MEM_AVAIL}MB (< 3GB — monitor)"
    else
        pass "Available memory: ${MEM_AVAIL}MB"
    fi

    # Swap
    SWAP_USED=$(free -m | grep "Swap:" | awk '{print $3}')
    if [ "$SWAP_USED" -gt 1000 ]; then
        fail "Swap used: ${SWAP_USED}MB (> 1GB — swap thrashing risk)"
    elif [ "$SWAP_USED" -gt 100 ]; then
        warn "Swap used: ${SWAP_USED}MB"
    else
        pass "Swap used: ${SWAP_USED}MB"
    fi

    # -- 2. GPU -------------------------------------------------------------------
    echo ""
    echo "--- GPU ---"
    if command -v nvidia-smi &>/dev/null; then
        nvidia-smi 2>&1 | head -15 || warn "nvidia-smi failed"
    else
        warn "nvidia-smi not available (expected on Tegra)"
    fi

    # tegrastats
    if command -v tegrastats &>/dev/null; then
        tegrastats --interval 0 --count 1 2>&1 || warn "tegrastats failed"
    fi

    # Check CUDA devices
    if [ -d /usr/local/cuda ]; then
        pass "CUDA installed"
    else
        warn "CUDA not found at /usr/local/cuda"
    fi

    # -- 3. CPU -------------------------------------------------------------------
    echo ""
    echo "--- CPU ---"
    echo "Load average: $(uptime | awk -F'load average:' '{print $2}')"

    # Top CPU processes
    echo ""
    echo "Top 5 CPU processes:"
    ps aux --sort=-%cpu | head -6 | tail -5 | awk '{printf "  %5s%% %6s MB  %s\n", $3, $6/1024, $11}'

    # Count cores
    CORES=$(nproc)
    CPU_1MIN=$(uptime | awk -F'load average:' '{print $2}' | awk -F',' '{print $1}' | xargs)
    if (( $(echo "$CPU_1MIN > $CORES * 0.8" | bc -l 2>/dev/null || echo 0) )); then
        warn "1-min load ($CPU_1MIN) > 80% of cores ($CORES)"
    else
        pass "CPU load: $CPU_1MIN (cores: $CORES)"
    fi

    # -- 4. Temperature ------------------------------------------------------------
    echo ""
    echo "--- Temperature ---"
    if [ -f /sys/devices/virtual/thermal/thermal_zone0/temp ]; then
        for zone in /sys/devices/virtual/thermal/thermal_zone*/temp; do
            TEMP=$(cat "$zone" 2>/dev/null || echo "0")
            TEMP_C=$((TEMP / 1000))
            TYPE=$(cat "${zone%/temp}/type" 2>/dev/null || echo "unknown")
            if [ "$TEMP_C" -gt 85 ]; then
                fail "Thermal zone $TYPE: ${TEMP_C}°C (THROTTLING LIKELY)"
            elif [ "$TEMP_C" -gt 75 ]; then
                warn "Thermal zone $TYPE: ${TEMP_C}°C"
            else
                pass "Thermal zone $TYPE: ${TEMP_C}°C"
            fi
        done
    else
        warn "No thermal zones found"
    fi

    # -- 5. Docker containers ------------------------------------------------------
    echo ""
    echo "--- Docker Resource Usage ---"
    docker stats --no-stream --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.MemPerc}}\t{{.PIDs}}" 2>/dev/null || warn "Docker stats unavailable"

    # -- 6. Disk -------------------------------------------------------------------
    echo ""
    echo "--- Disk ---"
    df -h / /home 2>/dev/null | grep -v "^Filesystem"

    # -- 7. OOM Check --------------------------------------------------------------
    echo ""
    echo "--- OOM Events ---"
    OOM_COUNT=$(dmesg 2>/dev/null | grep -c "Out of memory" || echo "0")
    if [ "${OOM_COUNT:-0}" -gt 0 ]; then
        fail "OOM events detected: $OOM_COUNT"
        dmesg 2>/dev/null | grep "Out of memory" | tail -3
    else
        pass "No OOM events"
    fi

    echo ""
    echo "============================================"
    echo " Resource Check Complete — $(date)"
    echo "============================================"
}

if [ "$MODE" = "--watch" ]; then
    while true; do
        clear
        check_once
        sleep "$INTERVAL"
    done
else
    check_once
fi
