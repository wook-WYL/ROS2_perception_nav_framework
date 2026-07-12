---
status: current
last_verified: 2026-07-09
verified_against: launch/system/system_bringup.launch.py + launch/perception/perception_bringup.launch.py + launch/navigation/navigation_pipeline.launch.py
---

# Launch Architecture

> 分层 Launch 结构、启动链、条件开关

---

## 1. Launch Call Graph

```mermaid
graph TB
    SYSTEM["launch/system/<br/>system_bringup.launch.py<br/><br/>Entry: Full System<br/>Staggered: 0/2/4/5/6s"]

    DRV_L["launch/drivers/<br/>sensors_bringup.launch.py<br/><br/>Module: Drivers"]
    PERC_L["launch/perception/<br/>perception_bringup.launch.py<br/><br/>Module: Perception"]
    NAV_L["launch/navigation/<br/>nav_bringup.launch.py<br/><br/>Module: Navigation"]
    CTRL_L["launch/control/<br/>control_bringup.launch.py<br/><br/>Module: Control"]
    MON_L["launch/debug/<br/>monitor_bringup.launch.py<br/><br/>Module: Monitor"]

    VSLAM_N["visual_slam/launch/<br/>visual_slam_bringup.launch.py<br/><br/>Component: VSLAM"]
    NVBLOX_N["nvblox_mapping/launch/<br/>nvblox_bringup.launch.py<br/><br/>Component: Nvblox"]
    NAV_PIPE["navigation/<br/>navigation_pipeline.launch.py<br/><br/>Pipeline: costmap_bridge + Nav2 + control"]

    SYSTEM -->|"t=0s"| DRV_L
    SYSTEM -->|"t=2s"| PERC_L
    SYSTEM -->|"t=4s"| NAV_L
    SYSTEM -->|"t=5s"| CTRL_L
    SYSTEM -->|"t=6s"| MON_L

    PERC_L -->|"t=0s"| VSLAM_N
    PERC_L -->|"t=3s"| NVBLOX_N
    NAV_L -->|"IncludeLaunch"| NAV_PIPE
```

## 2. Three-Tier Hierarchy

```
Tier 1: System Orchestrator
  └── launch/system/system_bringup.launch.py
        │
Tier 2: Module Coordinators
  ├── launch/drivers/sensors_bringup.launch.py
  ├── launch/perception/perception_bringup.launch.py
  ├── launch/navigation/nav_bringup.launch.py
  ├── launch/control/control_bringup.launch.py
  └── launch/debug/monitor_bringup.launch.py
        │
Tier 3: Component Launchers (inside packages)
  ├── src/perception/visual_slam/launch/visual_slam_bringup.launch.py
  ├── src/perception/nvblox/launch/nvblox_bringup.launch.py
  ├── launch/navigation/navigation_pipeline.launch.py
  ├── launch/navigation/nav2_bringup.launch.py
  └── launch/navigation/costmap_bridge.launch.py
```

**Each tier can be launched independently** — a developer debugging SLAM can run just the VSLAM component, not the whole system.

## 3. System Launch Details

**File**: [launch/system/system_bringup.launch.py](../launch/system/system_bringup.launch.py)

### Arguments

| Argument | Default | Options | Description |
|----------|---------|---------|-------------|
| `robot_namespace` | `robot_0` | any | ROS2 namespace for multi-robot |
| `use_sim_time` | `false` | `true/false` | Use `/clock` from simulator |
| `enable_drivers` | `true` | `true/false` | Launch sensor drivers |
| `enable_perception` | `true` | `true/false` | Launch VSLAM + Nvblox |
| `enable_navigation` | `true` | `true/false` | Launch Nav2 pipeline |
| `enable_control` | `true` | `true/false` | Launch robot controller |
| `enable_monitor` | `true` | `true/false` | Launch system monitor |
| `world_frame` | `map` | `map/odom` | World frame ID |

### Startup Timing

```
t=0s   ─ sensors_bringup     (needs nothing)
t=2s   ─ perception_bringup  (needs /camera/* from sensors)
  t=2s   ─ visual_slam       (needs IR stereo images)
  t=5s   ─ nvblox            (needs TF from VSLAM)
t=4s   ─ nav_bringup         (needs TF + odom from VSLAM)
t=5s   ─ control_bringup     (needs /cmd_vel from Nav2)
t=6s   ─ monitor_bringup     (independent)
```

## 4. Individual Launch Commands

### Full System (all modules)
```bash
ros2 launch system system_bringup.launch.py
ros2 launch system system_bringup.launch.py robot_namespace:=robot_1
ros2 launch system system_bringup.launch.py enable_navigation:=false
```

### Perception Only
```bash
ros2 launch perception perception_bringup.launch.py
ros2 launch perception perception_bringup.launch.py enable_vslam:=false
ros2 launch perception perception_bringup.launch.py enable_nvblox:=true
```

### Visual SLAM Only
```bash
ros2 launch visual_slam visual_slam_bringup.launch.py
ros2 launch visual_slam visual_slam_bringup.launch.py \
  image_topic_left:=/camera/left_ir/image_raw \
  image_topic_right:=/camera/right_ir/image_raw
```

### Nvblox Only
```bash
ros2 launch nvblox_mapping nvblox_bringup.launch.py
ros2 launch nvblox_mapping nvblox_bringup.launch.py enable_esdf:=false
```

### Navigation Only
```bash
ros2 launch navigation navigation_pipeline.launch.py
ros2 launch navigation nav_bringup.launch.py
```

### Camera Only (HOST)
```bash
ros2 launch camera_driver camera.launch.py
```

## 5. Navigation Pipeline Details

**File**: [launch/navigation/navigation_pipeline.launch.py](../launch/navigation/navigation_pipeline.launch.py)

This pipeline is the complete navigation system, launched in three stages:

| Stage | Time | Launch File | Purpose |
|-------|------|-------------|---------|
| 1 | t=0s | `costmap_bridge.launch.py` | Nvblox map → `/map` (QoS relay) |
| 2 | t=2s | `nav2_bringup.launch.py` | All 7 Nav2 lifecycle nodes |
| 3 | t=3s | `control_bringup.launch.py` | Robot controller |

### Arguments

| Argument | Default | Description |
|----------|---------|-------------|
| `params_file` | `config/nav2/nav2_params.yaml` | Nav2 parameters |
| `use_sim_time` | `false` | Simulation clock |
| `enable_costmap_bridge` | `true` | Toggle bridge |
| `enable_nav2` | `true` | Toggle Nav2 |
| `enable_control` | `false` | Toggle controller |
| `enable_depth_scan` | `false` | Toggle depth→scan |

## 6. Launch File Architecture Pattern

Each launch file follows this pattern:

```python
def generate_launch_description():
    args = [
        DeclareLaunchArgument("param_name", default_value="..."),
        DeclareLaunchArgument("enable_feature", default_value="true"),
    ]

    node = Node(
        condition=IfCondition("enable_feature"),
        package="...",
        executable="...",
        parameters=[PathJoinSubstitution([
            FindPackageShare("package"), "config", "params.yaml"
        ])],
    )

    ld = LaunchDescription(args)
    ld.add_action(node)
    return ld
```

**Key patterns**:
- `DeclareLaunchArgument` for every toggle
- `IfCondition` / `UnlessCondition` for conditional node launch
- `PathJoinSubstitution` + `FindPackageShare` for portability
- `TimerAction` for staggered startup in system/pipeline layers
- `IncludeLaunchDescription` for modularity

## 7. Launch File Inventory

### Active (Current)

| File | Tier | Role |
|------|------|------|
| `launch/system/system_bringup.launch.py` | 1 | Full system orchestrator |
| `launch/drivers/sensors_bringup.launch.py` | 2 | Sensor drivers (Orbbec) |
| `launch/sensors/camera.launch.py` | 3 | Gemini 335L camera |
| `launch/perception/perception_bringup.launch.py` | 2 | Perception orchestrator |
| `launch/navigation/nav_bringup.launch.py` | 2 | Navigation module entry |
| `launch/navigation/navigation_pipeline.launch.py` | 2 | Full navigation pipeline |
| `launch/navigation/nav2_bringup.launch.py` | 3 | Nav2 lifecycle nodes |
| `launch/navigation/costmap_bridge.launch.py` | 3 | Map + depth bridge |
| `launch/control/control_bringup.launch.py` | 2 | Controller module |
| `launch/debug/monitor_bringup.launch.py` | 2 | RViz + system monitor |

### Deprecated (for historical reference)

| File | Why Deprecated |
|------|---------------|
| `launch/slam/gemini_slam_bringup.launch.py` | Old host-side SLAM launcher |
| `launch/slam/visual_slam_docker.launch.py` | Old Docker VSLAM launcher |
| `launch/slam/imu_combiner.launch.py` | Old IMU combiner |
| `launch/mapping/mapping_pipeline.launch.py` | Old composable container approach |
| `launch/mapping/nvblox_debug.launch.py` | Old debug launcher |

## 8. Debug Launch

```bash
# Launch RViz + Monitor for diagnostics
ros2 launch debug monitor_bringup.launch.py

# System with extra debug output
ros2 launch system system_bringup.launch.py \
  ros_args:='--log-level debug'

# Check what nodes are running
ros2 node list
ros2 node info /visual_slam_node

# RViz with navigation config
rviz2 -d /workspaces/ros2_framework/config/rviz/navigation.rviz
```
