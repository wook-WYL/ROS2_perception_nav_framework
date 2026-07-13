---
status: current
last_verified: 2026-07-11
---

# Visual SLAM 参数调优

> 配置文件：`src/perception/visual_slam/config/visual_slam_params.yaml`

---

## 关键参数

### 相机和输入

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `camera_model` | `pinhole` | 相机模型。Gemini 335L 使用 pinhole |
| `input_image_width` | `848` | 输入图像宽度 |
| `input_image_height` | `480` | 输入图像高度 |
| `rectified_images` | `true` | 图像是否已矫正。Gemini 335L HW 矫正 = `true` |
| `num_cameras` | `2` | 相机数量。立体 = 2 |
| `image_sync_timeout` | `0.05` | 图像同步超时 (s) |

### 性能

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `enable_image_denoising` | `false` | 图像去噪。Orin NX 上建议关闭 |
| `num_gpus` | `1` | GPU 数量 |
| `gpu_id` | `0` | GPU ID |
| `horizontal_stereo_camera` | `true` | 水平立体相机 |
| `use_gpu_memory_for_features_gpu` | `false` | GPU 特征存储 |

### VIO

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `enable_localization_n_mapping` | `true` | 启用定位 + 建图。`false` = VIO only |
| `enable_ground_constraint_in_odometry` | `false` | 里程计地面约束 |
| `enable_ground_constraint_in_slam` | `false` | SLAM 地面约束 |
| `path_max_size` | `1024` | 路径最大点数 |

### IMU

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `enable_imu` | `true` | 启用 IMU |
| `enable_imu_fusion` | `false` | IMU 融合。先验证立体效果后再开启 |
| `imu_correction` | `true` | 重力对齐 |
| `imu_rate_hz` | `200.0` | IMU 频率 |
| `gyro_noise_density` | `0.000244` | 陀螺仪噪声密度 |
| `gyro_random_walk` | `0.000019393` | 陀螺仪随机游走 |
| `accel_noise_density` | `0.001862` | 加速度计噪声密度 |
| `accel_random_walk` | `0.003` | 加速度计随机游走 |
| `calibration_frequency` | `200.0` | 标定频率 |

### 定位

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `localization_sensitivity` | `0.12` | 定位灵敏度。**0.05-0.10** = 更敏感（纹理丰富场景），**0.15-0.20** = 更鲁棒（低纹理场景） |
| `denoise_input_images` | `false` | 输入图像去噪。关闭以保持 GPU 性能 |
| `force_update_localization` | `false` | 强制更新定位 |

### 同步

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `image_jitter_threshold_ms` | `70.0` | 立体同步抖动阈值 (ms)。30fps ≈ 33ms 间隔，设为 **70.0** 容忍 2 帧抖动 |

### 可视化

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `enable_slam_visualization` | `false` | SLAM 可视化主题。生产环境关闭 |
| `enable_landmarks_view` | `false` | 路标可视化 |
| `enable_observations_view` | `false` | 观测可视化 |
| `verbosity` | `1` | 日志级别。0=ERROR, 1=WARN, 2=INFO, 3=DEBUG |

---

## 常用调优场景

### 场景 1：跟踪频繁丢失

```yaml
enable_image_denoising: false → true    # 开启图像去噪
localization_sensitivity: 0.12 → 0.08   # 提高灵敏度
image_jitter_threshold_ms: 70 → 35      # 收紧同步容差
```

### 场景 2：低纹理环境

```yaml
localization_sensitivity: 0.12 → 0.18   # 降低灵敏度
enable_image_denoising: false → true    # 去噪可能帮助特征提取
```

### 场景 3：GPU 内存不足

```yaml
use_gpu_memory_for_features_gpu: false  # 保持关闭
path_max_size: 1024 → 512               # 减少路径缓存
enable_slam_visualization: false        # 确保关闭
```

### 场景 4：IMU 融合

```yaml
enable_imu_fusion: false → true          # 开启 IMU 融合
imu_correction: true                     # 保持重力对齐
# 确保 IMU 噪声参数与传感器匹配
```
