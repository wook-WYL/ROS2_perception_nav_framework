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
    NAV2_N["nav2_bringup/<br/>(official Nav2 bringup)<br/><br/>Component: Nav2"]

    SYSTEM -->|"t=0s"| DRV_L
    SYSTEM -->|"t=2s"| PERC_L
    SYSTEM -->|"t=4s"| NAV_L
    SYSTEM -->|"t=5s"| CTRL_L
    SYSTEM -->|"t=6s"| MON_L

    PERC_L -->|"t=0s"| VSLAM_N
    PERC_L -->|"t=3s"| NVBLOX_N
    NAV_L -->|"IncludeLaunch"| NAV2_N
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
  └── src/perception/nvblox/launch/nvblox_bringup.launch.py
```

**Each tier can be launched independently** — a developer debugging SLAM can run just the component, not the whole system.

## 3. System Launch Details

**File**: [launch/system/system_bringup.launch.py](../launch/system/system_bringup.launch.py)

### Arguments

| Argument | Default | Options | Description |
|---|---|---|---|
| `robot_namespace` | `robot_0` | any | ROS2 namespace for multi-robot |
| `use_sim_time` | `false` | `true/false` | Use `/clock` from simulator |
| `enable_drivers` | `true` | `true/false` | Launch sensor drivers |
| `enable_perception` | `true` | `true/false` | Launch VSLAM + Nvblox |
| `enable_navigation` | `true` | `true/false` | Launch Nav2 |
| `enable_control` | `true` | `true/false` | Launch robot controller |
| `enable_monitor` | `true` | `true/false` | Launch system monitor |
| `world_frame` | `map` | `map/odom` | World frame ID |

### Startup Timing

```
t=0s   ─ sensors_bringup     (needs nothing)
t=2s   ─ perception_bringup  (needs /camera/* from sensors)
  t=2s   ─ visual_slam       (needs images + IMU)
  t=5s   ─ nvblox            (needs TF from VSLAM)
t=4s   ─ nav_bringup         (needs TF + map from VSLAM)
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
ros2 launch visual_slam visual_slam_bringup.launch.py enable_loop_closure:=false
ros2 launch visual_slam visual_slam_bringup.launch.py \
  image_topic_left:=/camera/infra1 \
  image_topic_right:=/camera/infra2
```

### Nvblox Only
```bash
ros2 launch nvblox_mapping nvblox_bringup.launch.py
ros2 launch nvblox_mapping nvblox_bringup.launch.py enable_esdf:=false
```

### Navigation Only
```bash
ros2 launch navigation nav_bringup.launch.py localization:=slam
ros2 launch navigation nav_bringup.launch.py localization:=amcl \
  map:=/workspaces/ros2_framework/data/maps/my_map.yaml
```

### Drivers Only
```bash
ros2 launch drivers sensors_bringup.launch.py enable_realsense:=true enable_lidar:=false
```

## 5. Launch File Architecture

Each launch file follows this pattern:

```python
def generate_launch_description():
    args = [
        DeclareLaunchArgument("param_name", default_value="..."),
        DeclareLaunchArgument("enable_feature", default_value="true"),
    ]

    # Component with IfCondition for toggles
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
- `OpaqueFunction` when runtime logic is needed
- `TimerAction` for staggered startup in system layer

## 6. Debug Launch

```bash
# Launch just RViz + Monitor for diagnostics
ros2 launch debug monitor_bringup.launch.py \
  rviz_config:=/workspaces/ros2_framework/config/rviz/default.rviz

# System with extra debug output
ros2 launch system system_bringup.launch.py \
  ros_args:='--log-level debug'

# Check what nodes are running
ros2 node list
ros2 node info /visual_slam_node
```
