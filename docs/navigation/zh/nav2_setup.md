# Nav2 导航栈配置指南

> Nvblox + Nav2 完整自主导航链路 — 配置详解

---

## 1. 架构概览

```
Nvblox 占据栅格                    深度相机点云
        │                                    │
        ▼                                    ▼
  costmap_bridge                     局部代价地图
  (/nvblox_node/map_slice             (voxel_layer)
   → /map)                                  │
        │                                    │
        ▼                                    ▼
  全局代价地图                         障碍物检测
  (static_layer + inflation)          (marking + clearing)
        │                                    │
        └──────────┬─────────────────────────┘
                   ▼
           规划器服务器
           (Smac Hybrid-A*)
                   │
                   ▼ /plan
           控制器服务器
           (MPPI)
                   │
                   ▼ /cmd_vel
           速度平滑器
                   │
                   ▼ /cmd_vel (平滑后)
           机器人控制器
```

## 2. 前置条件

启动 Nav2 前，确保以下组件已运行：

| 组件 | 检查命令 | 状态 |
|---|---|---|
| Gemini 335L 相机 | `ros2 topic info /camera/depth/image_raw` | 必须 |
| Visual SLAM | `ros2 run tf2_ros tf2_echo map base_link` | 必须 |
| Nvblox | `ros2 topic info /nvblox_node/map_slice` | 必须 |
| TF 树 | `ros2 run tf2_ros tf2_echo map odom` | 必须 |

## 3. 快速启动

### 3.1 一键启动

```bash
# 全系统（传感器 + 感知 + 导航）
ros2 launch system system_bringup.launch.py

# 仅导航（需要感知已运行）
ros2 launch navigation navigation_pipeline.launch.py

# 最小化测试（仅 Nav2 + 桥接）
ros2 launch navigation nav_bringup.launch.py
```

### 3.2 发送导航目标

```bash
# RViz 中：点击 "2D Goal Pose" 工具，在地图上拖拽

# 或命令行：
ros2 run nav2_simple_commander demo_security --ros-args -p security_mode:=0
```

### 3.3 验证管线

```bash
# 检查 Nav2 节点是否激活
ros2 lifecycle list

# 检查规划输出
ros2 topic echo /plan --once

# 检查 cmd_vel 输出
ros2 topic echo /cmd_vel
```

## 4. 配置文件说明

| 文件 | 用途 |
|---|---|
| `config/nav2/nav2_params.yaml` | 完整 Nav2 参数（一站式配置） |
| `config/nav2/costmap_global.yaml` | 全局代价地图独立配置 |
| `config/nav2/costmap_local.yaml` | 局部代价地图独立配置 |
| `config/nav2/planner.yaml` | 规划器独立配置 |
| `config/nav2/controller.yaml` | 控制器独立配置 |
| `config/nav2/bt_navigator.yaml` | 行为树配置 |

## 5. 关键设计决策

### 5.1 为什么选择 Smac Hybrid-A* 规划器？

- **越野能力**：REEDS_SHEPP 运动模型支持前进和倒车机动
- **未知空间**：`allow_unknown: true` 允许穿越未探索区域
- **运动学约束**：最小转弯半径遵守差速驱动物理限制
- **平滑路径**：内置路径平滑，减少后处理需求

### 5.2 为什么选择 MPPI 控制器？

- **GPU 友好**：采样优化在 Jetson Orin 上可并行加速
- **动态调参**：通过 critic 权重即时调整，无需重新编译
- **预测能力强**：`time_steps * model_dt = 0.75s` 前向预测，避免局部极小值
- **障碍物感知**：`Obstacles` critic 提供直接的代价地图避障

### 5.3 为什么局部代价地图使用 Voxel Layer？

- **3D 感知**：相比 2D obstacle layer，更好地处理不平坦地形
- **点云输入**：直接使用深度相机点云，无需 LiDAR
- **光线追踪清除**：在 3D → 2D 投影中正确清除障碍物后方空间

## 6. 参数调优指南

### 机器人轮廓

```yaml
footprint: "[[0.3, 0.225], [0.3, -0.225], [-0.3, -0.225], [-0.3, 0.225]]"
# 长 0.6m × 宽 0.45m
```

### 代价地图分辨率

```yaml
resolution: 0.05  # 5cm — 细节与内存的最佳平衡
```

### 膨胀层

```yaml
inflation_radius: 0.55   # 机器人半径 (0.25) + 安全裕度 (0.3)
cost_scaling_factor: 3.0 # 指数衰减: 障碍物代价 / e^(距离 * 3)
```

### 控制器调优

| 参数 | 值 | 依据 |
|---|---|---|
| `vx_max` | 0.5 m/s | 机器人最大线速度 |
| `vx_min` | -0.2 m/s | 安全限制倒车速度 |
| `wz_max` | 1.0 rad/s | 机器人最大角速度 |
| `temperature` | 0.3 | 越低越确定，越高越探索 |
| `time_steps` | 15 | 20Hz 下 0.75s 预测时域 |
| `Obstacles.cost_weight` | 30.0 | 最高权重 — 安全第一 |

## 7. 故障排除

| 症状 | 检查 | 修复 |
|---|---|---|
| 无全局代价地图 | `/map` topic 是否存在 | 确保 Nvblox + costmap_bridge 运行 |
| 无局部代价地图 | `/camera/depth/points` 是否存在 | 在相机启动中启用点云 |
| 无路径规划 | TF 树是否完整 | `ros2 run tf2_ros tf2_echo map base_link` |
| cmd_vel 恒为 0 | Lifecycle 是否激活 | `ros2 lifecycle list` |
| 机器人撞墙 | 膨胀半径太小 | 增大 `inflation_radius` |
| 规划器超时 | 地图太大 | 减小地图尺寸或增大 `max_planning_time` |
