# Nav2 Navigation Stack Setup

> Nvblox + Nav2 完整自主导航链路配置指南

---

## 1. Architecture Overview

```
Nvblox Occupancy Grid             Depth Camera PointCloud
        │                                    │
        ▼                                    ▼
  costmap_bridge                     Local Costmap
  (/nvblox_node/map_slice             (voxel_layer)
   → /map)                                  │
        │                                    │
        ▼                                    ▼
  Global Costmap                      Obstacle Detection
  (static_layer + inflation)          (marking + clearing)
        │                                    │
        └──────────┬─────────────────────────┘
                   ▼
           Planner Server
           (Smac Hybrid-A*)
                   │
                   ▼ /plan
           Controller Server
           (MPPI)
                   │
                   ▼ /cmd_vel
           Velocity Smoother
                   │
                   ▼ /cmd_vel (smoothed)
           Robot Controller
```

## 2. Prerequisites

Before launching Nav2, ensure these are running:

| Component | Check | Status |
|---|---|---|
| Gemini 335L Camera | `ros2 topic info /camera/depth/image_raw` | Required |
| Visual SLAM | `ros2 run tf2_ros tf2_echo map base_link` | Required |
| Nvblox | `ros2 topic info /nvblox_node/map_slice` | Required |
| TF Tree | `ros2 run tf2_ros tf2_echo map odom` | Required |

## 3. Quick Start

### 3.1 Launch Everything

```bash
# Full system (sensors + perception + navigation)
ros2 launch system system_bringup.launch.py

# Navigation only (requires perception already running)
ros2 launch navigation navigation_pipeline.launch.py

# Minimal test (just Nav2 + bridge)
ros2 launch navigation nav_bringup.launch.py
```

### 3.2 Send Navigation Goal

```bash
# In RViz: Click "2D Goal Pose" tool and drag on map

# Or via CLI:
ros2 run nav2_simple_commander demo_security --ros-args -p security_mode:=0
```

### 3.3 Verify Pipeline

```bash
# Check that Nav2 nodes are active
ros2 lifecycle list

# Check planning output
ros2 topic echo /plan --once

# Check cmd_vel output
ros2 topic echo /cmd_vel
```

## 4. Configuration Files

| File | Purpose |
|---|---|
| `config/nav2/nav2_params.yaml` | Complete Nav2 parameters (all-in-one) |
| `config/nav2/costmap_global.yaml` | Global costmap standalone config |
| `config/nav2/costmap_local.yaml` | Local costmap standalone config |
| `config/nav2/planner.yaml` | Planner standalone config |
| `config/nav2/controller.yaml` | Controller standalone config |
| `config/nav2/bt_navigator.yaml` | Behavior tree config |

## 5. Key Design Decisions

### 5.1 Why Smac Hybrid-A* Planner?

- **Off-road capability**: REEDS_SHEPP motion model allows forward/reverse maneuvers
- **Unknown space**: `allow_unknown: true` enables planning through unexplored areas
- **Kinematic constraints**: Minimum turning radius respects differential drive physics
- **Smooth paths**: Built-in path smoothing reduces need for post-processing

### 5.2 Why MPPI Controller?

- **GPU-friendly**: Sampling-based optimization parallelizes well on Jetson Orin
- **Dynamic tuning**: Instantly re-tunable via critic weights without recompilation
- **Predictive**: Looks ahead `time_steps * model_dt = 0.75s` to avoid local minima
- **Obstacle cost**: `Obstacles` critic provides direct costmap-aware avoidance

### 5.3 Why Voxel Layer for Local Costmap?

- **3D-aware**: Handles uneven terrain better than 2D obstacle layer
- **PointCloud input**: Uses depth camera pointcloud without needing LiDAR
- **Ray casting**: Clears space behind obstacles (true 3D → 2D projection)

## 6. Parameter Tuning Guide

### Robot Footprint

```yaml
footprint: "[[0.3, 0.225], [0.3, -0.225], [-0.3, -0.225], [-0.3, 0.225]]"
# 0.6m length × 0.45m width
```

### Costmap Resolution

```yaml
resolution: 0.05  # 5cm — balances detail vs memory
```

### Inflation

```yaml
inflation_radius: 0.55   # Robot radius (0.25) + safety margin (0.3)
cost_scaling_factor: 3.0 # Exponential decay: obstacle cost / e^(distance * 3)
```

### Controller Tuning

| Parameter | Value | Rationale |
|---|---|---|
| `vx_max` | 0.5 m/s | Robot's max linear velocity |
| `vx_min` | -0.2 m/s | Limited reverse for safety |
| `wz_max` | 1.0 rad/s | Robot's max angular velocity |
| `temperature` | 0.3 | Lower = more deterministic; higher = more exploratory |
| `time_steps` | 15 | 0.75s lookahead @ 20Hz |
| `Obstacles.cost_weight` | 30.0 | Highest weight — safety first |

## 7. Troubleshooting

| Symptom | Check | Fix |
|---|---|---|
| No global costmap | `/map` topic exists | Ensure Nvblox + costmap_bridge running |
| No local costmap | `/camera/depth/points` exists | Enable pointcloud in camera launch |
| No path planning | TF tree intact | `ros2 run tf2_ros tf2_echo map base_link` |
| cmd_vel stuck at 0 | Lifecycle active | `ros2 lifecycle list` |
| Robot drives into walls | Inflation radius too small | Increase `inflation_radius` |
| Planner timeout | Map too large | Reduce map size or increase `max_planning_time` |
