---
status: current
last_verified: 2026-07-11
---

# Nvblox 参数调优

> 配置文件：`src/perception/nvblox/config/nvblox_base.yaml` + `nvblox_gemini335l.yaml`

---

## 关键参数

### 体素

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `voxel_size` | `0.05` | 体素大小 (m)。**越小** = 更精细 / 内存更大 |

### 积分速率

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `integrate_depth_rate_hz` | `30` | 深度积分频率 |
| `update_esdf_rate_hz` | `10` | ESDF 更新频率。降低以减少 GPU 负载 |
| `update_mesh_rate_hz` | `5` | Mesh 发布频率。**0** = 禁用 |
| `publish_layer_rate_hz` | `5` | 图层发布频率 |
| `publish_debug_vis_rate_hz` | `2` | 调试可视化频率 |

### 深度预处理

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `do_depth_preprocessing` | `false` | 深度预处理 |
| `depth_preprocessing_num_dilations` | `3` | 膨胀次数 |

### TSDF 积分器

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `projective_integrator_max_integration_distance_m` | `4.5` | 最大积分距离。Gemini 335L 最远 4.5m |
| `tsdf_integrator_max_weight` | `5.0` | 最大权重 |
| `truncation_distance_vox` | `4.0` | 截断距离（体素数） |

### ESDF

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `esdf_mode` | `2d` | ESDF 模式：`off` / `2d` / `3d` |
| `esdf_slice_height` | `0.0` | ESDF 切片高度 (m)。0 = 地面 |
| `esdf_slice_min_height` | `-0.1` | 切片最小高度 |
| `esdf_slice_max_height` | `0.3` | 切片最大高度 |

### 地图清理

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `map_clearing_radius_m` | `-1.0` | 地图清理半径。**-1** = 禁用（VSLAM 处理漂移） |

### 占用概率

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `occupied_probability` | `0.55` | 占据概率阈值 |
| `free_probability` | `0.45` | 自由概率阈值 |
| `unobserved_probability` | `0.5` | 未观测概率 |

### GPU 内存

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `max_tsdf_cache_size_mb` | (默认) | TSDF 缓存上限 |
| `max_esdf_cache_size_mb` | (默认) | ESDF 缓存上限 |
| `max_mesh_cache_size_mb` | (默认) | Mesh 缓存上限 |
| `cuda_stream_type` | `kBlocking` | CUDA 流类型 |

### 可视化

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `print_timings_to_console` | `false` | 打印计时（调试用） |
| `print_rates_to_console` | `false` | 打印速率 |
| `print_queue_drops_to_console` | `false` | 打印丢帧 |
| `print_statistics_on_console_period_ms` | `10000` | 统计打印周期 |

---

## 常用调优场景

### 场景 1：GPU 内存不足

```yaml
voxel_size: 0.05 → 0.10              # 体素增大一倍，内存减少 8 倍
update_mesh_rate_hz: 5 → 0            # 禁用 mesh
update_esdf_rate_hz: 10 → 5           # 降低 ESDF 更新频率
publish_layer_rate_hz: 5 → 2          # 降低图层发布
```

### 场景 2：地图太粗糙

```yaml
voxel_size: 0.05 → 0.03              # 更精细的体素（内存增 ~4.6 倍）
integrate_depth_rate_hz: 30 → 30      # 保持满帧
tsdf_integrator_max_weight: 5 → 10    # 更多帧融合
```

### 场景 3：导航需要更广的障碍物覆盖

```yaml
esdf_slice_min_height: -0.1 → -0.2    # 更低（捕捉凹陷）
esdf_slice_max_height: 0.3 → 0.5      # 更高（捕捉低矮障碍物）
esdf_mode: 2d → 3d                     # 3D ESDF（更准确但更慢）
```

### 场景 4：地图随机器人移动消失

```yaml
map_clearing_radius_m: -1.0 → 7.0     # 启用 7m 外的地图清理
# 注意：如果 VSLAM 漂移大，启用清理可能导致地图抖动
```
