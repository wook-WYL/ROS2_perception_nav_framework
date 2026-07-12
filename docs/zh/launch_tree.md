---
status: current
last_verified: 2026-07-09
verified_against: launch/system/system_bringup.launch.py + launch/perception/perception_bringup.launch.py + launch/navigation/navigation_pipeline.launch.py
translated_from: docs/launch_tree.md
translated_date: 2026-07-09
---

# Launch 架构

> 分层 Launch 结构、启动链、条件开关

---

## 1. Launch 调用图

```mermaid
graph TB
    SYSTEM["launch/system/<br/>system_bringup.launch.py<br/><br/>入口: 完整系统<br/>错峰启动: 0/2/4/5/6s"]

    DRV_L["launch/drivers/<br/>sensors_bringup.launch.py<br/><br/>模块: 驱动"]
    PERC_L["launch/perception/<br/>perception_bringup.launch.py<br/><br/>模块: 感知"]
    NAV_L["launch/navigation/<br/>nav_bringup.launch.py<br/><br/>模块: 导航"]
    CTRL_L["launch/control/<br/>control_bringup.launch.py<br/><br/>模块: 控制"]
    MON_L["launch/debug/<br/>monitor_bringup.launch.py<br/><br/>模块: 监控"]

    VSLAM_N["visual_slam/launch/<br/>visual_slam_bringup.launch.py<br/><br/>组件: VSLAM"]
    NVBLOX_N["nvblox_mapping/launch/<br/>nvblox_bringup.launch.py<br/><br/>组件: Nvblox"]
    NAV_PIPE["navigation/<br/>navigation_pipeline.launch.py<br/><br/>管道: costmap_bridge + Nav2 + control"]

    SYSTEM -->|"t=0s"| DRV_L
    SYSTEM -->|"t=2s"| PERC_L
    SYSTEM -->|"t=4s"| NAV_L
    SYSTEM -->|"t=5s"| CTRL_L
    SYSTEM -->|"t=6s"| MON_L

    PERC_L -->|"t=0s"| VSLAM_N
    PERC_L -->|"t=3s"| NVBLOX_N
    NAV_L -->|"IncludeLaunch"| NAV_PIPE
```

## 2. 三层架构

```
第一层: 系统编排器
  └── launch/system/system_bringup.launch.py
        │
第二层: 模块协调器
  ├── launch/drivers/sensors_bringup.launch.py
  ├── launch/perception/perception_bringup.launch.py
  ├── launch/navigation/nav_bringup.launch.py
  ├── launch/control/control_bringup.launch.py
  └── launch/debug/monitor_bringup.launch.py
        │
第三层: 组件启动器（位于各包内部）
  ├── src/perception/visual_slam/launch/visual_slam_bringup.launch.py
  ├── src/perception/nvblox/launch/nvblox_bringup.launch.py
  ├── launch/navigation/navigation_pipeline.launch.py
  ├── launch/navigation/nav2_bringup.launch.py
  └── launch/navigation/costmap_bridge.launch.py
```

**每一层均可独立启动** — 调试 SLAM 的开发者可以仅运行 VSLAM 组件，而无需启动整个系统。

## 3. 系统 Launch 详情

**文件**: [launch/system/system_bringup.launch.py](../launch/system/system_bringup.launch.py)

### 参数

| 参数 | 默认值 | 可选值 | 描述 |
|----------|---------|---------|-------------|
| `robot_namespace` | `robot_0` | 任意 | ROS2 命名空间（多机器人场景） |
| `use_sim_time` | `false` | `true/false` | 使用仿真器的 `/clock` |
| `enable_drivers` | `true` | `true/false` | 启动传感器驱动 |
| `enable_perception` | `true` | `true/false` | 启动 VSLAM + Nvblox |
| `enable_navigation` | `true` | `true/false` | 启动 Nav2 管道 |
| `enable_control` | `true` | `true/false` | 启动机器人控制器 |
| `enable_monitor` | `true` | `true/false` | 启动系统监控 |
| `world_frame` | `map` | `map/odom` | 世界帧 ID |

### 启动时序

```
t=0s   ─ sensors_bringup     （无需依赖）
t=2s   ─ perception_bringup  （需要传感器的 /camera/*）
  t=2s   ─ visual_slam       （需要 IR 立体图像）
  t=5s   ─ nvblox            （需要 VSLAM 的 TF）
t=4s   ─ nav_bringup         （需要 VSLAM 的 TF + odom）
t=5s   ─ control_bringup     （需要 Nav2 的 /cmd_vel）
t=6s   ─ monitor_bringup     （无依赖）
```

## 4. 独立 Launch 命令

### 完整系统（所有模块）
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

### 仅 Visual SLAM
```bash
ros2 launch visual_slam visual_slam_bringup.launch.py
ros2 launch visual_slam visual_slam_bringup.launch.py \
  image_topic_left:=/camera/left_ir/image_raw \
  image_topic_right:=/camera/right_ir/image_raw
```

### 仅 Nvblox
```bash
ros2 launch nvblox_mapping nvblox_bringup.launch.py
ros2 launch nvblox_mapping nvblox_bringup.launch.py enable_esdf:=false
```

### 仅导航
```bash
ros2 launch navigation navigation_pipeline.launch.py
ros2 launch navigation nav_bringup.launch.py
```

### 仅相机（HOST）
```bash
ros2 launch camera_driver camera.launch.py
```

## 5. Navigation Pipeline 详情

**文件**: [launch/navigation/navigation_pipeline.launch.py](../launch/navigation/navigation_pipeline.launch.py)

此管道是完整的导航系统，分三个阶段启动：

| 阶段 | 时间 | Launch 文件 | 用途 |
|-------|------|-------------|---------|
| 1 | t=0s | `costmap_bridge.launch.py` | Nvblox 地图 → `/map`（QoS 中继） |
| 2 | t=2s | `nav2_bringup.launch.py` | 全部 7 个 Nav2 生命周期 Node |
| 3 | t=3s | `control_bringup.launch.py` | 机器人控制器 |

### 参数

| 参数 | 默认值 | 描述 |
|----------|---------|-------------|
| `params_file` | `config/nav2/nav2_params.yaml` | Nav2 参数 |
| `use_sim_time` | `false` | 仿真时钟 |
| `enable_costmap_bridge` | `true` | 切换桥接开关 |
| `enable_nav2` | `true` | 切换 Nav2 开关 |
| `enable_control` | `false` | 切换控制器开关 |
| `enable_depth_scan` | `false` | 切换深度→扫描开关 |

## 6. Launch 文件架构模式

每个 Launch 文件遵循以下模式：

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

**关键模式**：
- 每个开关使用 `DeclareLaunchArgument`
- 使用 `IfCondition` / `UnlessCondition` 实现条件化 Node 启动
- 使用 `PathJoinSubstitution` + `FindPackageShare` 实现可移植性
- 在系统/管道层使用 `TimerAction` 实现错峰启动
- 使用 `IncludeLaunchDescription` 实现模块化

## 7. Launch 文件清单

### 当前活跃

| 文件 | 层级 | 角色 |
|------|------|------|
| `launch/system/system_bringup.launch.py` | 1 | 完整系统编排器 |
| `launch/drivers/sensors_bringup.launch.py` | 2 | 传感器驱动（Orbbec） |
| `launch/sensors/camera.launch.py` | 3 | Gemini 335L 相机 |
| `launch/perception/perception_bringup.launch.py` | 2 | 感知编排器 |
| `launch/navigation/nav_bringup.launch.py` | 2 | 导航模块入口 |
| `launch/navigation/navigation_pipeline.launch.py` | 2 | 完整导航管道 |
| `launch/navigation/nav2_bringup.launch.py` | 3 | Nav2 生命周期 Node |
| `launch/navigation/costmap_bridge.launch.py` | 3 | 地图 + 深度桥接 |
| `launch/control/control_bringup.launch.py` | 2 | 控制器模块 |
| `launch/debug/monitor_bringup.launch.py` | 2 | RViz + 系统监控 |

### 已弃用（历史参考）

| 文件 | 弃用原因 |
|------|---------------|
| `launch/slam/gemini_slam_bringup.launch.py` | 旧的 HOST 端 SLAM 启动器 |
| `launch/slam/visual_slam_docker.launch.py` | 旧的 Docker VSLAM 启动器 |
| `launch/slam/imu_combiner.launch.py` | 旧的 IMU 合并器 |
| `launch/mapping/mapping_pipeline.launch.py` | 旧的可组合容器方案 |
| `launch/mapping/nvblox_debug.launch.py` | 旧的调试启动器 |

## 8. 调试启动

```bash
# 启动 RViz + 监控以进行诊断
ros2 launch debug monitor_bringup.launch.py

# 带额外调试输出的系统启动
ros2 launch system system_bringup.launch.py \
  ros_args:='--log-level debug'

# 检查正在运行的 Node
ros2 node list
ros2 node info /visual_slam_node

# 使用导航配置启动 RViz
rviz2 -d /workspaces/ros2_framework/config/rviz/navigation.rviz
```
