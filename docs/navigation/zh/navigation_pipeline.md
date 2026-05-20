# 导航管线

> Nvblox → Nav2 完整导航管线的端到端数据流与计算图

---

## 1. 管线架构

```mermaid
graph TD
    subgraph SENSORS["传感器输入"]
        DEPTH["/camera/depth/image_raw<br/>30 Hz"]
        POINTS["/camera/depth/points<br/>30 Hz"]
        IR1["/camera/infra1/image_rect_raw<br/>30 Hz"]
        IR2["/camera/infra2/image_rect_raw<br/>30 Hz"]
    end

    subgraph PERCEPTION["感知层（Mapping Pipeline）"]
        VSLAM["Visual SLAM<br/>立体 VIO"]
        NVBLOX["Nvblox<br/>TSDF/ESDF"]
    end

    subgraph BRIDGE["Costmap Bridge"]
        MB["map_bridge<br/>QoS 转发"]
    end

    subgraph NAV2["Nav2 栈"]
        GC["全局代价地图<br/>static + inflation"]
        LC["局部代价地图<br/>voxel + inflation"]
        PL["规划器服务器<br/>Smac Hybrid-A*"]
        CT["控制器服务器<br/>MPPI"]
        BT["BT Navigator<br/>行为树"]
        VS["速度平滑器"]
    end

    subgraph CONTROL["机器人控制"]
        RC["机器人控制器<br/>cmd_vel → 电机"]
    end

    SENSORS --> PERCEPTION
    PERCEPTION -->|"/nvblox_node/map_slice"| BRIDGE
    BRIDGE -->|"/map"| GC
    POINTS -->|"/camera/depth/points"| LC
    VSLAM -->|"/tf"| GC
    VSLAM -->|"/tf"| LC
    VSLAM -->|"/odom"| CT
    GC --> PL
    PL -->|"/plan"| CT
    LC --> CT
    CT -->|"/cmd_vel"| VS
    VS -->|"/cmd_vel 平滑后"| RC
    BT --> PL
    BT --> CT
```

## 2. Launch 文件层级

```
navigation_pipeline.launch.py          # 顶层编排
├── costmap_bridge.launch.py           # 第一阶段 (t=0)
│   ├── map_bridge (节点)
│   └── depth_to_scan (节点, 可选)
├── nav2_bringup.launch.py             # 第二阶段 (t=2s)
│   ├── controller_server (lifecycle)
│   ├── planner_server (lifecycle)
│   ├── behavior_server (lifecycle)
│   ├── bt_navigator (lifecycle)
│   ├── waypoint_follower (lifecycle)
│   ├── velocity_smoother (lifecycle)
│   └── lifecycle_manager (lifecycle)
└── control_bringup.launch.py          # 第三阶段 (t=3s)
    └── robot_controller (节点)
```

## 3. Lifecycle 管理

Nav2 使用 ROS2 Lifecycle 节点管理状态：

```
unconfigured → inactive → active
                 ↑            │
                 └── error ←──┘
```

**lifecycle_manager** 自动：
1. 检测所有 Nav2 节点就绪
2. 按顺序配置和激活
3. 检测节点崩溃并重新激活
4. 处理 bond 连接（心跳检测）

```bash
# 查看所有节点状态
ros2 lifecycle list

# 手动激活（调试用）
ros2 lifecycle set /controller_server activate
```

## 4. 启动时序

```
T=0s:  costmap_bridge 启动
       ├── map_bridge 订阅 /nvblox_node/map_slice
       └── 发布首帧 /map (TRANSIENT_LOCAL)

T=2s:  Nav2 lifecycle 节点启动
       ├── lifecycle_manager 检测所有节点
       ├── 配置 → 激活每个节点
       ├── 全局代价地图订阅 /map
       ├── 局部代价地图订阅 /camera/depth/points
       └── 规划器/控制器就绪，等待目标

T=3s:  机器人控制器启动
       └── 订阅 /cmd_vel

T=4s:  全系统运行
       └── 可接收 2D Goal Pose
```

## 5. 数据主题汇总

| Topic | 类型 | 频率 | 发布者 | 订阅者 |
|---|---|---|---|---|
| `/nvblox_node/map_slice` | OccupancyGrid | 5 Hz | Nvblox | map_bridge |
| `/map` | OccupancyGrid | 5 Hz | map_bridge | 全局代价地图 |
| `/camera/depth/points` | PointCloud2 | 30 Hz | 相机 | 局部代价地图 (VoxelLayer) |
| `/plan` | Path | 按需 | 规划器服务器 | 控制器, RViz |
| `/local_plan` | Path | 20 Hz | 控制器 | RViz |
| `/cmd_vel` | Twist | 20 Hz | 速度平滑器 | 机器人控制器 |
| `/global_costmap/costmap_raw` | OccupancyGrid | 0.5 Hz | 全局代价地图 | RViz |
| `/local_costmap/costmap_raw` | OccupancyGrid | 2 Hz | 局部代价地图 | RViz |

## 6. 恢复行为

当机器人卡住时，BT Navigator 触发恢复行为：

| 行为 | 触发条件 | 动作 |
|---|---|---|
| **Spin** | 路径被阻塞 | 原地旋转 360° 扫描新路径 |
| **BackUp** | 狭窄空间卡住 | 后退 0.3m 重试 |
| **DriveOnHeading** | 局部障碍物 | 沿当前方向直行清除 |
| **Wait** | 临时阻塞 | 等待 2s 后重试 |

恢复行为在 `behavior_server` 中配置，由 `bt_navigator` 的行为树触发。

## 7. 导航命令接口

```bash
# CLI: 发送导航目标
ros2 run nav2_simple_commander nav2_commander --ros-args \
  -p x:=5.0 -p y:=3.0 -p yaw:=0.0

# Action API: NavigateToPose
ros2 action send_goal /navigate_to_pose nav2_msgs/action/NavigateToPose \
  "{pose: {header: {frame_id: map}, pose: {position: {x: 5.0, y: 3.0}, orientation: {w: 1.0}}}}"

# 取消导航
ros2 action send_goal /navigate_to_pose nav2_msgs/action/NavigateToPose \
  "{}" --cancel
```
