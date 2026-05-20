# Navigation Performance Analysis

> Jetson Orin NX 上的 Nav2 导航栈性能分析

---

## 1. Target Platform

| Component | Spec |
|---|---|
| **Platform** | Jetson Orin NX 16GB |
| **CPU** | 8-core ARM Cortex-A78AE |
| **GPU** | 1024-core NVIDIA Ampere, 32 Tensor Cores |
| **Memory** | 16 GB LPDDR5 |
| **Storage** | NVMe SSD |
| **OS** | Ubuntu 22.04 + ROS2 Humble |

## 2. Expected Performance Budget

### 2.1 CPU Budget

| Component | Target CPU % | Frequency | Notes |
|---|---|---|---|
| **Visual SLAM** | 20–30% | 30 Hz | Stereo VIO on GPU |
| **Nvblox** | 5–10% | 30 Hz | GPU-accelerated TSDF |
| **Global Costmap** | < 1% | 0.5 Hz | Static layer, small update |
| **Local Costmap** | 2–5% | 5 Hz | Voxel + PointCloud processing |
| **Planner Server** | 1–2% spike | on demand | Smac Hybrid-A* |
| **Controller Server (MPPI)** | 3–5% | 20 Hz | Sampling-based, GPU-friendly |
| **BT Navigator** | < 1% | 10 Hz loop | Lightweight state machine |
| **map_bridge** | < 1% | 5 Hz | Simple relay |
| **depth_to_scan** | 2–3% | 10 Hz | NumPy processing |
| **Total Nav2** | **< 12%** | — | Navigation only |
| **Total System** | **< 45%** | — | All components |

### 2.2 Memory Budget

| Component | Memory |
|---|---|
| Visual SLAM | ~500 MB |
| Nvblox (voxel 0.05) | ~200 MB |
| Global Costmap | ~10 MB |
| Local Costmap | ~20 MB |
| Planner (Smac) | ~50 MB |
| Controller (MPPI) | ~30 MB |
| **Total Nav2** | **~110 MB** |
| **Total System** | **~1.5 GB** |

### 2.3 Latency Budget

| Path | Target Latency |
|---|---|
| Depth Image → Local Costmap | < 200 ms |
| Goal Pose → First /plan | < 1000 ms |
| /plan → /cmd_vel | < 50 ms |
| Sensor → Motor Command | < 300 ms |

## 3. Performance Tuning

### 3.1 Costmap Tuning

```yaml
# Fast but detailed
global_costmap:
  update_frequency: 1.0     # Reduce for CPU savings (was 1.0)
  publish_frequency: 0.5    # RViz only, not performance-critical
  resolution: 0.05          # 5cm — good detail/memory balance

local_costmap:
  update_frequency: 5.0     # Match sensor rate / 6
  width: 4                  # 4m × 4m window — covers robot + safety
  height: 4                 # Smaller = faster updates
  resolution: 0.05          # Match global resolution
```

### 3.2 Planner Tuning

```yaml
planner_server:
  GridBased:
    max_iterations: 500000      # Lower = faster, may not find path
    max_planning_time: 5.0      # Max 5s planning (real-time constraint)
    tolerance: 0.5              # Coarser tolerance = faster convergence
    downsample_costmap: false   # 5cm res doesn't need downsampling
    angle_quantization_bins: 72 # 5° resolution — good balance
```

### 3.3 Controller Tuning

```yaml
controller_server:
  FollowPath:
    time_steps: 15              # 0.75s horizon @ 20Hz
    batch_size: 500             # More samples = better plan, slower
    iteration_count: 1          # Single iteration for speed
    model_dt: 0.05              # 20Hz control loop match

    # Speed-safe MPPI
    temperature: 0.3            # Lower = less exploration = faster
```

## 4. Optimization Strategies

### 4.1 CPU Optimization

1. **Reduce local costmap resolution to 0.1m** for 4x fewer cells
2. **Increase costmap update interval** if robot speed < 0.5 m/s
3. **Disable MPPI visualization** in production
4. **Use obstacle_layer instead of voxel_layer** for flat terrain (simpler)

### 4.2 GPU Optimization

1. **Nvblox already uses GPU** — no Nav2 GPU changes needed
2. **MPPI on CPU** — batch sampling on CPU is fine for 500 samples
3. **Consider MPPI GPU** — `nav2_mppi_controller` supports GPU optimization

### 4.3 Memory Optimization

1. **Reduce global costmap size**: use `rolling_window: true` if map is large
2. **Reduce voxel_layer z_voxels**: 8 instead of 16 for flat terrain
3. **Disable unused plugins**: Remove `obstacle_layer` if using `voxel_layer`

## 5. Monitoring Commands

```bash
# CPU usage per Nav2 node
ps -eo pid,comm,%cpu --sort=-%cpu | grep -E "controller|planner|costmap|bridge"

# Memory usage
ps -eo pid,comm,rss --sort=-rss | grep -E "controller|planner|costmap|bridge"

# GPU usage (Jetson specific)
tegrastats --interval 1000

# Topic rates (should be stable)
ros2 topic hz /global_costmap/costmap_raw &
ros2 topic hz /local_costmap/costmap_raw &
ros2 topic hz /cmd_vel &

# ROS2 node info
ros2 node info /controller_server
ros2 node info /planner_server

# End-to-end latency test
ros2 topic delay /camera/depth/points /cmd_vel
```

## 6. Controller Comparison

| Metric | MPPI (current) | DWB | TEB |
|---|---|---|---|
| **CPU Usage** | Medium (3-5%) | Low (1-2%) | High (8-12%) |
| **Path Quality** | Good | Good | Excellent |
| **Dynamic Obstacles** | Yes (costmap critics) | Yes (trajectory scoring) | Yes (timed elastic band) |
| **Off-road Suitability** | Good | Fair | Excellent |
| **Tuning Complexity** | Medium (critic weights) | Low (scoring params) | High (many params) |
| **GPU Acceleration** | Yes | No | No |
| **Reverse Capable** | Yes (limited) | No | Yes |
| **Recommendation** | **Current choice** | Simpler alternative | For complex terrain |

### When to switch from MPPI:

- **To DWB**: If MPPI CPU usage too high and terrain is simple
- **To TEB**: If off-road terrain requires precise kinematic constraints

## 7. Benchmark Results (Target)

| Metric | Target | Critical |
|---|---|---|
| Costmap update rate | >= 5 Hz (local) | Yes |
| Planner frequency | >= 1 Hz | No |
| Controller frequency | >= 20 Hz | Yes |
| cmd_vel output rate | >= 20 Hz | Yes |
| End-to-end latency | < 300 ms | Yes |
| CPU usage (Nav2 only) | < 15% | No |
| Memory usage (Nav2 only) | < 200 MB | No |
