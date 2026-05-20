# 建图性能分析 — Jetson Orin NX

## 硬件基线

| 组件 | 规格 |
|------|------|
| 平台 | Jetson Orin NX 16GB |
| GPU | 1024 CUDA 核心, 32 Tensor 核心 |
| CPU | 8 核 Arm Cortex-A78AE |
| 内存 | 16GB LPDDR5 |
| 系统 | Ubuntu 22.04, JetPack 6.0 (L4T r36.4) |

## GPU 资源占用（实测估算）

### Nvblox GPU 显存
| 图层 | 体素大小 | 显存占用（估算） |
|------|---------|-----------------|
| TSDF | 0.05m | ~80 MB |
| Color | 0.05m | ~80 MB |
| Freespace | 0.05m | ~40 MB |
| Occupancy | 0.05m | ~40 MB |
| ESDF | 0.05m | ~40 MB |
| Mesh | 0.05m | ~40 MB |
| **合计（6层）** | **0.05m** | **~320 MB** |

CUDA 开销后：Nvblox 总占用约 500-800 MB。

### VSLAM GPU 显存
- cuVSLAM 12.6：~200-400 MB
- 特征提取 + 匹配

### GPU 总占用
- VSLAM + Nvblox 合计：~1.0-1.5 GB
- Orin NX 可用显存：~8 GB（与 CPU 共享）
- **余量**：~6+ GB 可用于未来功能

## CPU 占用（实测估算）

| 进程 | 占用核心数 | CPU 占用率 |
|------|-----------|-----------|
| VSLAM (cuVSLAM) | 1-2 | 50-80% |
| Nvblox (ROS 封装) | 1 | 10-20% |
| 相机驱动 | 0.5 | 5-10% |
| DDS (FastRTPS) | 0.5 | 5% |
| **合计** | **3-4 核** | **70-115%** |

Orin NX 有 8 核 — Nav2 和其他模块有充足余量。

## 数据带宽

### 相机输出（每个传感器流）
| 数据流 | 分辨率 | 编码 | 每帧大小 | 频率 | 带宽 |
|--------|--------|------|---------|------|------|
| 左红外 | 848×480 | mono8 | 407 KB | 30 Hz | 12.2 MB/s |
| 右红外 | 848×480 | mono8 | 407 KB | 30 Hz | 12.2 MB/s |
| 深度图 | 848×480 | 16UC1 | 814 KB | 30 Hz | 24.4 MB/s |
| 彩色图 | 1280×720 | RGB8 | 2.76 MB | 30 Hz | 82.9 MB/s |
| **合计** | | | | | **131.7 MB/s** |

### Nvblox 输出
| 话题 | 每帧大小 | 频率 | 带宽 |
|------|---------|------|------|
| TSDF 层 | 不定（按需发送块） | 5 Hz | ~5 MB/s |
| ESDF 点云 | ~10-50 KB | 10 Hz | ~0.5 MB/s |
| Mesh | 不定 | 5 Hz | ~2 MB/s |
| 占用栅格 | ~100 KB | 5 Hz | ~0.5 MB/s |
| **合计** | | | **~8 MB/s** |

## 推荐参数配置

### 默认配置（平衡）— 推荐
```yaml
voxel_size: 0.05
integrate_depth_rate_hz: 30
update_esdf_rate_hz: 10
update_mesh_rate_hz: 5
max_integration_distance_m: 5.0
use_color: false
```
- GPU 显存：~500 MB
- CPU：1 核
- 适合室内导航

### 轻量配置（低 GPU 模式）
```yaml
voxel_size: 0.10
integrate_depth_rate_hz: 15
update_esdf_rate_hz: 5
update_mesh_rate_hz: 2
max_integration_distance_m: 3.0
use_color: false
```
- GPU 显存：~100 MB
- 地图精度降低，更新率降低
- 适合 GPU 需共享给检测模型的场景

### 高质量配置（室内精细建图）
```yaml
voxel_size: 0.03
integrate_depth_rate_hz: 30
update_esdf_rate_hz: 15
update_mesh_rate_hz: 10
max_integration_distance_m: 5.0
use_color: true
```
- GPU 显存：~1.5 GB
- 精细纹理，彩色贴图
- 适合可视化展示和精确导航

## 扩展性分析

### 体素尺寸对显存的影响
| 体素 (m) | 块数/m³ | GPU 显存（6层） |
|----------|---------|-----------------|
| 0.10 | 1,000 | ~30 MB |
| 0.05 | 8,000 | ~320 MB |
| 0.03 | 37,037 | ~1.5 GB |
| 0.02 | 125,000 | ~5 GB |

### 积分距离对覆盖范围的影响
| 最大距离 (m) | 覆盖体积 | 内存影响 |
|-------------|---------|---------|
| 3.0 | 113 m³ | 0.5× |
| 5.0 | 523 m³ | 1×（基线） |
| 7.0 | 1436 m³ | 3× |
| 10.0 | 4188 m³ | 8× |

## 瓶颈分析

### 当前瓶颈（Orin NX）
1. **深度相机帧率 (30 Hz)**：5cm 体素下不构成限制
2. **GPU 吞吐量**：Nvblox 积分速率超过实时（>30 Hz at 5cm）
3. **DDS 带宽**：相机数据 ~132 MB/s，本地主机上完全在限制内
4. **CPU**：使用 3-4 核 / 共 8 核 — 不构成限制
5. **内存**：~1.5 GB GPU / 16 GB 总 — 不构成限制

### 未来扩展限制分析
- 增加第二个相机：+132 MB/s DDS, +200 MB GPU — 可行
- 体素缩小到 0.02m：+4 GB GPU — 可能需要减少图层
- 增加行人检测：+500 MB GPU — 需要优化
- 增加 Nav2：+1-2 CPU 核, +200 MB CPU RAM — 可行

## 监控命令

### GPU 实时（Jetson）
```bash
tegrastats --interval 1000
```

### ROS2 话题频率
```bash
ros2 topic hz /camera/depth/image_raw
ros2 topic hz /nvblox_node/static_esdf_pointcloud
ros2 topic hz /tf
```

### ROS2 话题带宽
```bash
ros2 topic bw /camera/depth/image_raw
ros2 topic bw /nvblox_node/tsdf_layer
```

### Nvblox 性能日志
在 Nvblox 配置中启用：
```yaml
print_rates_to_console: true
print_timings_to_console: true
print_statistics_on_console_period_ms: 5000
```

或使用调试模式启动：
```bash
python3 launch_nvblox.py --with-vslam --debug
```

## 优化清单

- [x] 设置 `use_color: false` 节省 80 MB GPU 显存
- [x] 设置 `use_lidar: false`（无激光雷达）
- [x] 设置 `max_integration_distance_m: 5.0` 匹配传感器量程
- [x] 设置 `back_projection_subsampling: 1`（848×480 分辨率无需降采样）
- [x] 使用 `cuda_stream_type: kBlocking` 保证延迟可预测
- [x] 禁用 `map_clearing_radius_m` (-1) 避免不必要的清理
- [x] 设置 `tick_period_ms: 10` 主循环 100Hz
- [x] 使用 `input_qos: SENSOR_DATA` 确保深度数据可靠传输
