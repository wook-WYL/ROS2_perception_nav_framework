---
status: current
last_verified: 2026-07-11
---

# Nav2 导航参数调优

> 配置文件：`config/nav2/nav2_params.yaml`

---

## 关键参数位置

```
config/nav2/
├── nav2_params.yaml      ← 主配置文件（所有 Nav2 参数）
├── bt_navigator.xml       ← Behavior Tree XML
├── bt_navigator.yaml      ← BT Navigator 独立配置
├── controller.yaml        ← MPPI Controller 独立配置
├── planner.yaml           ← Smac Planner 独立配置
├── costmap_global.yaml    ← 全局代价地图独立配置
└── costmap_local.yaml     ← 局部代价地图独立配置
```

---

## MPPI Controller 参数

### 运动限制

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `vx_max` | `0.5` | 最大前进速度 (m/s) |
| `vx_min` | `-0.2` | 最大后退速度 (m/s) |
| `wz_max` | `1.0` | 最大转向速度 (rad/s) |

### 采样参数

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `time_steps` | `15` | 预测步数 |
| `model_dt` | `0.05` | 每步时长 (s)，预测窗口 = time_steps × model_dt = 0.75s |
| `batch_size` | `500` | 采样批大小。GPU 富裕可增大到 1000，性能不足减小到 200 |
| `temperature` | `0.3` | 探索温度。**0.1** = 更确定（狭窄通道），**0.5** = 更探索（开阔场景） |
| `iteration_count` | `1` | 优化迭代次数。增大可能改善路径但增加延迟 |

### Critic 权重

| Critic | 权重 | 作用 |
|--------|------|------|
| `PathAlignCritic` | `20` | 跟随全局路径的倾向。↑ 更贴路径，↓ 更灵活 |
| `GoalCritic` | `15` | 朝向目标的倾向。↑ 更快到达 |
| `PathAngleCritic` | `10` | 路径角度偏差惩罚 |
| `ObstaclesCritic` | `30` | **最高权重** — 避障。↓ 更激进，↑ 更保守 |
| `GoalAngleCritic` | `5` | 到达时朝向精度 |
| `PreferForwardCritic` | `3` | 前进偏好。差速机器人建议保留 |

---

## Smac Planner 参数

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `tolerance` | `0.25` | 路径容差 (m) |
| `downsample_costmap` | `false` | 是否降采样代价地图 |
| `downsampling_factor` | `1` | 降采样因子 |
| `max_iterations` | `500000` | 最大迭代次数 |
| `max_planning_time` | `5.0` | 最大规划时间 (s) |
| `motion_model_for_search` | `REEDS_SHEPP` | 运动模型 |
| `minimum_turning_radius` | `0.4` | 最小转弯半径 (m) |
| `reverse_penalty` | `2.0` | 倒车惩罚。**>1.0** 减少倒车，**<1.0** 允许更多倒车 |
| `analytic_expansion_ratio` | `3.5` | 分析扩展比例 |

---

## 代价地图参数

### 全局代价地图

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `resolution` | `0.05` | 分辨率 (m)。减小 → 更精细但更慢 |
| `inflation_radius` | `0.55` | 膨胀半径 (m)。机器人半径 + 安全距离 |
| `cost_scaling_factor` | `3.0` | 代价缩放。**较大值** = 更陡的代价梯度 |

### 局部代价地图

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `width` / `height` | `4` | 窗口大小 (m)。增大 → 感知更远 |
| `rolling_window` | `true` | 是否跟随机器人移动 |
| `voxel_layer.z_resolution` | `0.05` | Z 轴分辨率 |
| `voxel_layer.z_voxels` | `16` | Z 轴体素数 |
| `obstacle_max_range` | `5.0` | 障碍物检测最大距离 (m) |
| `obstacle_min_range` | `0.2` | 障碍物检测最小距离 (m) |

---

## 常用调优场景

### 场景 1：机器人贴墙太近 / 撞墙

```yaml
inflation_radius: 0.55 → 0.7       # 增大安全距离
Obstacles.cost_weight: 30 → 45     # 加强避障
vx_max: 0.5 → 0.3                  # 降低速度
```

### 场景 2：路径规划太慢

```yaml
max_iterations: 500000 → 100000    # 限制搜索
tolerance: 0.25 → 0.5              # 增大容差
analytic_expansion_ratio: 3.5 → 5   # 更激进的分析扩展
```

### 场景 3：机器人经常后退

```yaml
reverse_penalty: 2.0 → 3.5          # 更不倾向倒车
PreferForwardCritic.cost_weight: 3 → 8  # 强化前进偏好
```

### 场景 4：狭窄通道过不去

```yaml
inflation_radius: 0.55 → 0.35       # 减小安全距离（需确保机器人尺寸准确）
temperature: 0.3 → 0.5              # 更多探索
batch_size: 500 → 1000              # 更多采样
```
