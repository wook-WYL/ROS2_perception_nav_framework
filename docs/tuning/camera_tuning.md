---
status: current
last_verified: 2026-07-11
---

# 相机参数调优

> 配置文件：`config/camera/gemini335l_params.yaml`

---

## 关键参数

### 基础设置

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `camera_name` | `camera` | 相机命名空间 |
| `device_num` | `1` | 设备编号（多相机时递增） |
| `device_preset` | `Default` | 预设模式：`Default` / `Hand` / `HighAccuracy` / `HighDensity` / `MediumDensity` |
| `time_domain` | `global` | 时间域。`global` = 系统时间 |
| `enable_sync_host_time` | `true` | 同步主机时间 |

### 深度流

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `enable_depth` | `true` | 启用深度 |
| `depth_width` / `depth_height` | `0`（使用默认） | 深度分辨率。`0` = 默认 640×400 |
| `depth_fps` | `0`（默认 30） | 深度帧率 |
| `depth_format` | `ANY` | 深度格式：`ANY` / `Y16` |
| `depth_registration` | `true` | 深度对齐到彩色 |
| `align_mode` | `HW` | 对齐模式：`HW` / `SW` |
| `enable_laser` | `true` | 激光投影器（暗环境下必须开启） |

### 立体 IR（VSLAM 输入）

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `enable_left_ir` | `true` | 左 IR |
| `enable_right_ir` | `true` | 右 IR |
| `left_ir_width` / `left_ir_height` | `0` | IR 分辨率。默认 848×480 |
| `left_ir_format` | `ANY` | IR 格式：`ANY` / `Y8` |
| `enable_ir_auto_exposure` | `true` | IR 自动曝光 |
| `ir_exposure` | `-1` | IR 曝光（-1 = 自动） |
| `ir_gain` | `-1` | IR 增益（-1 = 自动） |

### 同步

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `enable_frame_sync` | `true` | **必须开启** — 硬件帧同步，VSLAM 依赖此功能 |
| `sync_mode` | `standalone` | 同步模式 |

### 噪声过滤

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `enable_noise_removal_filter` | `true` | 噪声去除 |
| `noise_removal_filter_min_diff` | `256` | 最小差异 |
| `noise_removal_filter_max_size` | `80` | 最大尺寸 |
| `enable_spatial_filter` | `false` | 空间滤波（更多 GPU/CPU） |
| `enable_temporal_filter` | `false` | 时域滤波 |
| `enable_hole_filling_filter` | `false` | 空洞填充 |

### IMU

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `enable_accel` | `true` | 加速度计 |
| `accel_rate` | `200hz` | 加速度计频率 |
| `accel_range` | `4g` | 加速度计量程 |
| `enable_gyro` | `true` | 陀螺仪 |
| `gyro_rate` | `200hz` | 陀螺仪频率 |
| `gyro_range` | `1000dps` | 陀螺仪量程 |
| `linear_accel_cov` | `0.01` | 加速度计协方差 |
| `angular_vel_cov` | `0.01` | 陀螺仪协方差 |

### TF

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `publish_tf` | `true` | 发布相机 sensor TF 帧。VSLAM 需要此功能 |
| `tf_publish_rate` | `30.0` | TF 发布频率 |

---

## 常用调优场景

### 场景 1：VSLAM 初始化困难

```yaml
enable_ir_auto_exposure: true → false   # 手动曝光
ir_exposure: -1 → 3000                  # 固定曝光值
enable_laser: true                       # 确保激光开启
device_preset: Default → HighAccuracy   # 更高精度的深度
```

### 场景 2：深度图噪点太多

```yaml
enable_noise_removal_filter: true
enable_spatial_filter: false → true      # 开启空间滤波（性能代价）
enable_temporal_filter: false → true     # 开启时域滤波
```

### 场景 3：低光环境

```yaml
enable_laser: true                        # 必须开启
enable_ir_auto_exposure: true → false    # 关闭自动曝光
ir_exposure: -1 → 15000                  # 增大曝光
ir_gain: -1 → 32                         # 增大增益
```

### 场景 4：减小 CPU/带宽

```yaml
enable_color: true → false               # 关闭彩色流
enable_point_cloud: true → false         # 关闭点云
enable_colored_point_cloud: false        # 保持关闭
```
