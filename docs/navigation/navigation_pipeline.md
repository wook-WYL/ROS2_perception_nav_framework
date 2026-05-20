# Navigation Pipeline

> Nvblox → Nav2 完整导航管线的端到端数据流与计算图

---

## 1. Pipeline Architecture

```mermaid
graph TD
    subgraph SENSORS["Sensor Input"]
        DEPTH["/camera/depth/image_raw<br/>30 Hz"]
        POINTS["/camera/depth/points<br/>30 Hz"]
        IR1["/camera/infra1/image_rect_raw<br/>30 Hz"]
        IR2["/camera/infra2/image_rect_raw<br/>30 Hz"]
    end

    subgraph PERCEPTION["Perception (Mapping Pipeline)"]
        VSLAM["Visual SLAM<br/>Stereo VIO"]
        NVBLOX["Nvblox<br/>TSDF/ESDF"]
    end

    subgraph BRIDGE["Costmap Bridge"]
        MB["map_bridge<br/>QoS relay"]
    end

    subgraph NAV2["Nav2 Stack"]
        GC["Global Costmap<br/>static + inflation"]
        LC["Local Costmap<br/>voxel + inflation"]
        PL["Planner Server<br/>Smac Hybrid-A*"]
        CT["Controller Server<br/>MPPI"]
        BT["BT Navigator<br/>Behavior Tree"]
        VS["Velocity Smoother"]
    end

    subgraph CONTROL["Robot Control"]
        RC["Robot Controller<br/>cmd_vel → motor"]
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
    VS -->|"/cmd_vel smoothed"| RC
    BT --> PL
    BT --> CT
```

## 2. Launch File Hierarchy

```
navigation_pipeline.launch.py          # Top-level orchestrator
├── costmap_bridge.launch.py           # Stage 1 (t=0)
│   ├── map_bridge (node)
│   └── depth_to_scan (node, optional)
├── nav2_bringup.launch.py             # Stage 2 (t=2s)
│   ├── controller_server (lifecycle)
│   ├── planner_server (lifecycle)
│   ├── behavior_server (lifecycle)
│   ├── bt_navigator (lifecycle)
│   ├── waypoint_follower (lifecycle)
│   ├── velocity_smoother (lifecycle)
│   └── lifecycle_manager (lifecycle)
└── control_bringup.launch.py          # Stage 3 (t=3s)
    └── robot_controller (node)
```

## 3. Lifecycle Management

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

## 4. Startup Sequence

```
T=0s:  costmap_bridge starts
       ├── map_bridge subscribes to /nvblox_node/map_slice
       └── Publishes first /map (TRANSIENT_LOCAL)

T=2s:  Nav2 lifecycle nodes start
       ├── lifecycle_manager detects all nodes
       ├── Configures → Activates each node
       ├── Global costmap subscribes to /map
       ├── Local costmap subscribes to /camera/depth/points
       └── Planner/Controller ready for goals

T=3s:  Robot controller starts
       └── Subscribes to /cmd_vel

T=4s:  Full system operational
       └── Ready for 2D Goal Pose
```

## 5. Data Topics Summary

| Topic | Type | Rate | Publisher | Consumer |
|---|---|---|---|---|
| `/nvblox_node/map_slice` | OccupancyGrid | 5 Hz | Nvblox | map_bridge |
| `/map` | OccupancyGrid | 5 Hz | map_bridge | Global Costmap |
| `/camera/depth/points` | PointCloud2 | 30 Hz | Camera | Local Costmap (VoxelLayer) |
| `/plan` | Path | on demand | Planner Server | Controller, RViz |
| `/local_plan` | Path | 20 Hz | Controller | RViz |
| `/cmd_vel` | Twist | 20 Hz | Velocity Smoother | Robot Controller |
| `/global_costmap/costmap_raw` | OccupancyGrid | 0.5 Hz | Global Costmap | RViz |
| `/local_costmap/costmap_raw` | OccupancyGrid | 2 Hz | Local Costmap | RViz |

## 6. Recovery Behaviors

当机器人卡住时，BT Navigator 触发恢复行为：

| Behavior | Trigger | Action |
|---|---|---|
| **Spin** | Path blocked | 原地旋转 360° 扫描新路径 |
| **BackUp** | Stuck in narrow space | 后退 0.3m 重试 |
| **DriveOnHeading** | Local obstacle | 沿当前方向直行清除 |
| **Wait** | Temporary blockage | 等待 2s 后重试 |

恢复行为在 `behavior_server` 中配置，由 `bt_navigator` 的 behavior tree 触发。

## 7. Navigation Command Interface

```bash
# CLI: Send navigation goal
ros2 run nav2_simple_commander nav2_commander --ros-args \
  -p x:=5.0 -p y:=3.0 -p yaw:=0.0

# Action API: NavigateToPose
ros2 action send_goal /navigate_to_pose nav2_msgs/action/NavigateToPose \
  "{pose: {header: {frame_id: map}, pose: {position: {x: 5.0, y: 3.0}, orientation: {w: 1.0}}}}"

# Cancel navigation
ros2 action send_goal /navigate_to_pose nav2_msgs/action/NavigateToPose \
  "{}" --cancel
```
