# 导航性能分析

> Jetson Orin NX 上的 Nav2 导航栈性能分析

---

## 1. 目标平台

| 组件 | 规格 |
|---|---|
| **平台** | Jetson Orin NX 16GB |
| **CPU** | 8核 ARM Cortex-A78AE |
| **GPU** | 1024核 NVIDIA Ampere, 32 Tensor Cores |
| **内存** | 16 GB LPDDR5 |
| **存储** | NVMe SSD |
| **系统** | Ubuntu 22.04 + ROS2 Humble |

## 2. 预期性能预算

### 2.1 CPU 预算

| 组件 | 目标 CPU% | 频率 | 备注 |
|---|---|---|---|
| **Visual SLAM** | 20–30% | 30 Hz | GPU 加速立体 VIO |
| **Nvblox** | 5–10% | 30 Hz | GPU 加速 TSDF |
| **全局代价地图** | < 1% | 0.5 Hz | 静态层，小范围更新 |
| **局部代价地图** | 2–5% | 5 Hz | Voxel + PointCloud 处理 |
| **规划器服务器** | 1–2% 尖峰 | 按需 | Smac Hybrid-A* |
| **控制器服务器 (MPPI)** | 3–5% | 20 Hz | 采样优化，GPU友好 |
| **BT Navigator** | < 1% | 10 Hz loop | 轻量状态机 |
| **map_bridge** | < 1% | 5 Hz | 简单转发 |
| **depth_to_scan** | 2–3% | 10 Hz | NumPy 处理 |
| **Nav2 合计** | **< 12%** | — | 仅导航 |
| **系统合计** | **< 45%** | — | 全部组件 |

### 2.2 内存预算

| 组件 | 内存 |
|---|---|
| Visual SLAM | ~500 MB |
| Nvblox (0.05m 体素) | ~200 MB |
| 全局代价地图 | ~10 MB |
| 局部代价地图 | ~20 MB |
| 规划器 (Smac) | ~50 MB |
| 控制器 (MPPI) | ~30 MB |
| **Nav2 合计** | **~110 MB** |
| **系统合计** | **~1.5 GB** |

### 2.3 延迟预算

| 路径 | 目标延迟 |
|---|---|
| 深度图 → 局部代价地图 | < 200 ms |
| 目标位姿 → 首帧 /plan | < 1000 ms |
| /plan → /cmd_vel | < 50 ms |
| 传感器 → 电机指令 | < 300 ms |

## 3. 性能调优

### 3.1 代价地图调优

```yaml
# 快速但详细
global_costmap:
  update_frequency: 1.0     # 降低可省 CPU
  publish_frequency: 0.5    # 仅 RViz 显示，非性能关键
  resolution: 0.05          # 5cm — 细节与内存的良好平衡

local_costmap:
  update_frequency: 5.0     # 匹配传感器频率 / 6
  width: 4                  # 4m × 4m 窗口 — 覆盖机器人 + 安全距离
  height: 4                 # 越小更新越快
  resolution: 0.05          # 与全局分辨率一致
```

### 3.2 规划器调优

```yaml
planner_server:
  GridBased:
    max_iterations: 500000      # 越低越快，但可能找不到路径
    max_planning_time: 5.0      # 最多 5s 规划（实时约束）
    tolerance: 0.5              # 越粗容差收敛越快
    downsample_costmap: false   # 5cm 分辨率无需降采样
    angle_quantization_bins: 72 # 5° 分辨率 — 良好平衡
```

### 3.3 控制器调优

```yaml
controller_server:
  FollowPath:
    time_steps: 15              # 20Hz 下 0.75s 时域
    batch_size: 500             # 更多采样 = 更好轨迹，但更慢
    iteration_count: 1          # 单次迭代保证速度
    model_dt: 0.05              # 匹配 20Hz 控制周期

    # 速度优化 MPPI
    temperature: 0.3            # 越低探索越少 = 越快
```

## 4. 优化策略

### 4.1 CPU 优化

1. **降低局部代价地图分辨率至 0.1m** — 体素数量减少 4 倍
2. **增大代价地图更新间隔** — 如果机器人速度 < 0.5 m/s
3. **生产环境禁用 MPPI 可视化**
4. **在平坦地形使用 obstacle_layer 替代 voxel_layer** — 更简单的处理

### 4.2 GPU 优化

1. **Nvblox 已使用 GPU** — Nav2 无需额外 GPU 改动
2. **MPPI 在 CPU 运行** — 500 采样在 CPU 上足够
3. **可考虑 MPPI GPU 模式** — `nav2_mppi_controller` 支持 GPU 加速

### 4.3 内存优化

1. **减小全局代价地图尺寸** — 大范围地图使用 `rolling_window: true`
2. **减小 voxel_layer z_voxels** — 平坦地形用 8 而非 16
3. **禁用未使用的插件** — 使用了 voxel_layer 就移除 obstacle_layer

## 5. 监控命令

```bash
# Nav2 节点 CPU 使用率
ps -eo pid,comm,%cpu --sort=-%cpu | grep -E "controller|planner|costmap|bridge"

# 内存使用
ps -eo pid,comm,rss --sort=-rss | grep -E "controller|planner|costmap|bridge"

# GPU 使用（Jetson 专用）
tegrastats --interval 1000

# Topic 频率（应稳定）
ros2 topic hz /global_costmap/costmap_raw &
ros2 topic hz /local_costmap/costmap_raw &
ros2 topic hz /cmd_vel &

# ROS2 节点信息
ros2 node info /controller_server
ros2 node info /planner_server

# 端到端延迟测试
ros2 topic delay /camera/depth/points /cmd_vel
```

## 6. 控制器对比

| 指标 | MPPI（当前） | DWB | TEB |
|---|---|---|---|
| **CPU 使用** | 中 (3-5%) | 低 (1-2%) | 高 (8-12%) |
| **路径质量** | 良好 | 良好 | 优秀 |
| **动态避障** | 支持 (costmap critics) | 支持 (trajectory scoring) | 支持 (timed elastic band) |
| **越野适应性** | 良好 | 一般 | 优秀 |
| **调参复杂度** | 中 (critic 权重) | 低 (scoring params) | 高 (参数很多) |
| **GPU 加速** | 支持 | 不支持 | 不支持 |
| **倒车能力** | 支持 (受限) | 不支持 | 支持 |
| **推荐** | **当前选择** | 更简单替代方案 | 复杂地形 |

### 何时从 MPPI 切换：

- **切换到 DWB**：MPPI CPU 使用率过高且地形简单
- **切换到 TEB**：越野地形需要精确的运动学约束

## 7. 基准测试目标

| 指标 | 目标值 | 是否关键 |
|---|---|---|
| 代价地图更新频率 | >= 5 Hz (局部) | 是 |
| 规划器频率 | >= 1 Hz | 否 |
| 控制器频率 | >= 20 Hz | 是 |
| cmd_vel 输出频率 | >= 20 Hz | 是 |
| 端到端延迟 | < 300 ms | 是 |
| CPU 使用率 (仅 Nav2) | < 15% | 否 |
| 内存使用 (仅 Nav2) | < 200 MB | 否 |
