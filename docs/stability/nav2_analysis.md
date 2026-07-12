# Nav2 稳定性分析

**日期**：2026-05-20
**修复后状态**：🔶 可启动运行 — 9 个节点全部运行，生命周期需手动转换

---

## 当前状态

Nav2 通过独立启动脚本 `scripts/launch_nav2.py` 在 ros2_mapping 容器内运行。所有 9 个节点进程均正常运行：
- `global_costmap` + `local_costmap`
- `planner_server` + `controller_server`
- `behavior_server` + `bt_navigator`
- `waypoint_follower` + `velocity_smoother`
- `lifecycle_manager`

`ros2_framework_shell` 容器（原 Nav2 宿主编排容器）于 5 月 17 日以代码 137 (OOM Kill) 退出，不再使用。

## 配置分析

Nav2 配置（`config/nav2/nav2_params.yaml`）结构良好，但存在以下已修复的集成问题：

### Global Costmap

```yaml
global_costmap:
  global_frame: "map"
  robot_base_frame: "base_link"
  resolution: 0.05
  plugins: ["static_layer", "inflation_layer"]
  static_layer:
    map_subscribe_transient_local: true  # 期望 /map topic
```

**已修复的问题**：
1. ✅ `static_layer` 订阅 `/map` (TRANSIENT_LOCAL QoS) — costmap_bridge 已启动并发布 /map
2. ✅ `/map` 由 costmap_bridge 提供 (Nvblox → OccupancyGrid)
3. 🔶 `global_frame: "map"` 需要 `map → odom → base_link` TF 链 — VSLAM 已发布，但 global_costmap 的 TF buffer 查找失败

### Local Costmap

```yaml
local_costmap:
  global_frame: "odom"
  robot_base_frame: "base_link"
  resolution: 0.05
  rolling_window: true
  width: 4  # 4m 窗口
  height: 4
  plugins: ["voxel_layer", "inflation_layer"]
  voxel_layer:
    observation_sources: "camera_pointcloud"
    camera_pointcloud:
      topic: "/camera/depth/points"
      data_type: "PointCloud2"
      max_obstacle_height: 2.0
      obstacle_max_range: 5.0
```

**已修复/存在的问题**：
1. ✅ `/camera/depth/points` — 相机启动后正常发布
2. ⚠️ `observation_sources` 仅有一个来源 — 无 LiDAR 回退
3. ⚠️ `width: 4, height: 4` — 对 0.5 m/s 机器人来说窗口很小（最高速度下仅约 4 秒行程）

### Planner Server

```yaml
planner_server:
  expected_planner_frequency: 1.0
  planner_plugins: ["GridBased"]
  GridBased:
    plugin: "nav2_smac_planner/SmacPlannerHybrid"
    tolerance: 0.5
    allow_unknown: true
    max_iterations: 500000
    max_planning_time: 5.0
```

**问题**：
- `max_iterations: 500000` 对 Jetson 来说过高 — CPU 负载下可能导致规划超时
- `allow_unknown: true` 配合可能过时的全局地图 = 可能规划穿过未知区域
- **实测**：planner_server 配置时 SmacPlannerHybrid 插件加载成功

### Controller Server

```yaml
controller_server:
  controller_frequency: 20.0
  controller_plugins: ["FollowPath"]
  FollowPath:
    plugin: "nav2_mppi_controller::MPPIController"
    batch_size: 500
    time_steps: 15
    model_dt: 0.05
    iteration_count: 1
    critics: ["PathAlignCritic", "GoalCritic", "PathAngleCritic",
              "ObstaclesCritic", "GoalAngleCritic", "PreferForwardCritic"]
```

**已修复的问题**：
1. ✅ MPPI Critic 插件名 — 修正为正确的 `*Critic` 后缀
2. ⚠️ MPPI 在 Jetson 上 20 Hz + batch_size=500 为 GPU 密集型
3. ⚠️ `iteration_count: 1` — 非常低，可能产生低质量轨迹
4. ⚠️ 未配置回退控制器（如 DWB、RPP）

**实测验证**：controller_server 配置时所有 MPPI Critic 插件加载成功（修复后）。

### Behavior Tree

```yaml
bt_navigator:
  odom_topic: "/visual_slam/tracking/odometry"  # ✅ 已修复
  global_frame: "map"
  robot_base_frame: "base_link"
  default_nav_to_pose_bt_xml: "/workspaces/ros2_framework/config/nav2/bt_navigator.xml"  # ✅ 已修复
```

**已修复的问题**：
1. ✅ `odom_topic` 从 `/odom` 修正为 `/visual_slam/tracking/odometry`
2. ✅ 创建了自定义 BT XML，包含 Recovery 回退逻辑

### Lifecycle Manager

```yaml
lifecycle_manager:
  autostart: true
  node_names:
    - "controller_server"
    - "planner_server"
    - "behavior_server"
    - "bt_navigator"
    - "waypoint_follower"
    - "velocity_smoother"
```

**问题**：
- `bond_timeout: 4.0` — Jetson 负载下较为紧张；节点可能被过早终止
- `bond_respawn_max_duration: 10.0` — 重生窗口较短
- 🔶 **lifecycle_manager 未自动转换节点** — 进程运行但 bond/transition 机制未触发（与 DDS 节点发现问题相关）

## 已完成修复（按优先级排列）

### 立即修复（阻塞性）

1. ✅ **修正里程计 topic** — 重映射 `/odom` → `/visual_slam/tracking/odometry`
2. ✅ **创建 Behavior Tree XML** — 最小可行的 NavigateToPose BT，含 Recovery 节点
3. ✅ **启动 costmap_bridge** — 将 Nvblox 输出发布为 `/map`

### 短期修复（稳定性）

4. ✅ **修正 MPPI Critic 名称** — 所有 6 个 critic 添加 `Critic` 后缀
5. ✅ **修正 ROS_DOMAIN_ID** — Nav2 启动时指定 DOMAIN_ID=99
6. ✅ **修正 lifecycle_manager 节点名** — 从 `lifecycle_manager_navigation` 改为 `lifecycle_manager`（匹配 params 文件）

### 可选优化

7. 将 `max_iterations` 降至 100000（适配 Jetson）
8. 将 MPPI `iteration_count` 提升至 2
9. 添加 `nav2_dwb_controller/DwbController` 作为回退
10. 将 `bond_timeout` 提升至 10.0

## Nav2 运行所需的依赖链

```
[相机运行] → [图像] → [VSLAM 跟踪] → [TF: map→odom→base_link]  ✅
                                      → [里程计]                  ✅
[VSLAM + Nvblox] → [/nvblox_node/static_occupancy_grid]          ✅
[costmap_bridge] → [/map]                                         ✅
[相机] → [/camera/depth/points] → [本地代价地图 Voxel Layer]       ✅
```

所有依赖现均已满足，Nav2 可在手动生命周期转换后运行。
