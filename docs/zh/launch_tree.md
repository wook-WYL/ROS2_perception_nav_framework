# Launch 架构

> 分层 Launch 结构、启动链、条件开关

---

## 1. Launch 调用图

```mermaid
graph TB
    SYSTEM["launch/system/<br/>system_bringup.launch.py<br/><br/>入口：全系统<br/>分阶段：0/2/4/5/6 秒"]

    DRV_L["launch/drivers/<br/>sensors_bringup.launch.py<br/><br/>模块：驱动"]
    PERC_L["launch/perception/<br/>perception_bringup.launch.py<br/><br/>模块：感知"]
    NAV_L["launch/navigation/<br/>nav_bringup.launch.py<br/><br/>模块：导航"]
    CTRL_L["launch/control/<br/>control_bringup.launch.py<br/><br/>模块：控制"]
    MON_L["launch/debug/<br/>monitor_bringup.launch.py<br/><br/>模块：监控"]

    VSLAM_N["visual_slam/launch/<br/>visual_slam_bringup.launch.py<br/><br/>组件：VSLAM"]
    NVBLOX_N["nvblox_mapping/launch/<br/>nvblox_bringup.launch.py<br/><br/>组件：Nvblox"]
    NAV2_N["nav2_bringup/<br/>（官方 Nav2 bringup）<br/><br/>组件：Nav2"]

    SYSTEM -->|"t=0s"| DRV_L
    SYSTEM -->|"t=2s"| PERC_L
    SYSTEM -->|"t=4s"| NAV_L
    SYSTEM -->|"t=5s"| CTRL_L
    SYSTEM -->|"t=6s"| MON_L

    PERC_L -->|"t=0s"| VSLAM_N
    PERC_L -->|"t=3s"| NVBLOX_N
    NAV_L -->|"IncludeLaunch"| NAV2_N
```

## 2. 三级层级结构

```
第一级：系统编排器
  └── launch/system/system_bringup.launch.py
        │
第二级：模块协调器
  ├── launch/drivers/sensors_bringup.launch.py
  ├── launch/perception/perception_bringup.launch.py
  ├── launch/navigation/nav_bringup.launch.py
  ├── launch/control/control_bringup.launch.py
  └── launch/debug/monitor_bringup.launch.py
        │
第三级：组件启动器（包内）
  ├── src/perception/visual_slam/launch/visual_slam_bringup.launch.py
  └── src/perception/nvblox/launch/nvblox_bringup.launch.py
```

**每一级都可以独立启动** — 调试 SLAM 时可以只启动组件，而无需启动整个系统。

## 3. 系统 Launch 参数说明

**文件**: [launch/system/system_bringup.launch.py](../launch/system/system_bringup.launch.py)

### 参数列表

| 参数 | 默认值 | 可选值 | 说明 |
|---|---|---|---|
| `robot_namespace` | `robot_0` | 任意 | 多机器人 ROS2 命名空间 |
| `use_sim_time` | `false` | `true/false` | 使用仿真 `/clock` |
| `enable_drivers` | `true` | `true/false` | 启动传感器驱动 |
| `enable_perception` | `true` | `true/false` | 启动 VSLAM + Nvblox |
| `enable_navigation` | `true` | `true/false` | 启动 Nav2 |
| `enable_control` | `true` | `true/false` | 启动机器人控制器 |
| `enable_monitor` | `true` | `true/false` | 启动系统监视器 |
| `world_frame` | `map` | `map/odom` | 世界坐标系 ID |

### 启动时序

```
t=0s   ─ sensors_bringup     （不依赖任何模块）
t=2s   ─ perception_bringup  （需要传感器 /camera/*）
  t=2s   ─ visual_slam       （需要图像 + IMU）
  t=5s   ─ nvblox            （需要 VSLAM 发布的 TF）
t=4s   ─ nav_bringup         （需要 VSLAM 发布的 TF + map）
t=5s   ─ control_bringup     （需要 Nav2 发布的 /cmd_vel）
t=6s   ─ monitor_bringup     （独立运行）
```

## 4. 各模块独立启动命令

### 全系统（所有模块）
```bash
ros2 launch system system_bringup.launch.py
ros2 launch system system_bringup.launch.py robot_namespace:=robot_1
ros2 launch system system_bringup.launch.py enable_navigation:=false
```

### 仅感知
```bash
ros2 launch perception perception_bringup.launch.py
ros2 launch perception perception_bringup.launch.py enable_vslam:=false
ros2 launch perception perception_bringup.launch.py enable_nvblox:=true
```

### 仅视觉 SLAM
```bash
ros2 launch visual_slam visual_slam_bringup.launch.py
ros2 launch visual_slam visual_slam_bringup.launch.py enable_loop_closure:=false
ros2 launch visual_slam visual_slam_bringup.launch.py \
  image_topic_left:=/camera/infra1 \
  image_topic_right:=/camera/infra2
```

### 仅 Nvblox
```bash
ros2 launch nvblox_mapping nvblox_bringup.launch.py
ros2 launch nvblox_mapping nvblox_bringup.launch.py enable_esdf:=false
```

### 仅导航
```bash
ros2 launch navigation nav_bringup.launch.py localization:=slam
ros2 launch navigation nav_bringup.launch.py localization:=amcl \
  map:=/workspaces/ros2_framework/data/maps/my_map.yaml
```

### 仅驱动
```bash
ros2 launch drivers sensors_bringup.launch.py enable_realsense:=true enable_lidar:=false
```

## 5. Launch 文件架构模式

每个 launch 文件遵循此模式：

```python
def generate_launch_description():
    args = [
        DeclareLaunchArgument("param_name", default_value="..."),
        DeclareLaunchArgument("enable_feature", default_value="true"),
    ]

    # 使用 IfCondition 实现条件控制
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

**关键模式**:
- 每个开关使用 `DeclareLaunchArgument`
- `IfCondition` / `UnlessCondition` 实现条件启动
- `PathJoinSubstitution` + `FindPackageShare` 保证可移植性
- 需要运行时逻辑时使用 `OpaqueFunction`
- 系统层使用 `TimerAction` 实现分阶段启动

## 6. 调试启动

```bash
# 仅启动 RViz + 监视器进行诊断
ros2 launch debug monitor_bringup.launch.py \
  rviz_config:=/workspaces/ros2_framework/config/rviz/default.rviz

# 全系统 + 调试日志
ros2 launch system system_bringup.launch.py \
  ros_args:='--log-level debug'

# 检查运行中的节点
ros2 node list
ros2 node info /visual_slam_node
```
