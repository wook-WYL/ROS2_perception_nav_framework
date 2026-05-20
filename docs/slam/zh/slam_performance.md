# Visual SLAM 性能报告 — Gemini 335L + Jetson Orin NX

## 测试环境

| 组件 | 详情 |
|---|---|
| 平台 | Jetson Orin NX 16GB |
| JetPack | 6.0 (L4T r36.4) |
| GPU | Orin (nvgpu), CUDA 12.6 |
| Docker | isaac_ros_dev-aarch64:latest |
| cuVSLAM | 12.6 |
| ROS2 | Humble |
| 相机 | Orbbec Gemini 335L, USB 3.2 |

## 资源占用

### 进程级

| 进程 | CPU | 内存 | 位置 |
|---|---|---|---|
| `orbbec_camera_node` | 17.4% | 0.6% | 主机 |
| `component_container` (VSLAM) | 19.4% | 3.3% | Docker |
| **CPU 总计** | **~37%** | **~4%** | |
| **内存总计（VSLAM 容器）** | — | 424.6 MiB | Docker |

### GPU

| 指标 | 数值 |
|---|---|
| NVIDIA 驱动 | 540.4.0 |
| CUDA 版本 | 12.6 |
| GPU 利用率 | 不可用（Orin iGPU 限制） |
| cuVSLAM 预热时间 | 0.108s |

## 帧率

| 数据流 | 目标 | 实际 | 状态 |
|---|---|---|---|
| 左红外 (848×480) | 30 fps | 29.9-30.1 fps | 稳定 |
| 右红外 (848×480) | 30 fps | 29.9-30.1 fps | 稳定 |
| VSLAM 里程计 | 30 fps | 29.9-30.1 fps | 稳定 |
| TF (VSLAM) | 30 fps | 30.0 fps | 稳定 |
| TF (驱动，全部帧) | 30 fps | 85-104 fps（突发） | 稳定 |

## 延迟

| 流水线阶段 | 估计延迟 |
|---|---|
| 相机采集 → ROS2 发布 | ~1-2 ms |
| 主机 → Docker DDS | < 1 ms |
| Nitros GPU 传输 | < 0.5 ms |
| cuVSLAM 处理 | ~30 ms（一帧） |
| 端到端总延迟 | ~33 ms（1 帧） |

## 推荐分辨率

| 分辨率 | fps | GPU 负载（估计） | 画质 | 建议 |
|---|---|---|---|---|
| 848×480 | 30 | 中 | 最优 | **当前配置** — 良好平衡 |
| 640×400 | 30 | 低 | 良好 | 省电模式 |
| 640×480 | 30 | 中 | 良好 | 备选方案 |
| 424×240 | 60 | 中低 | 一般 | 高速模式 |
| 1280×720 | 15 | 高 | 极佳 | 建图质量优先（降帧率） |

**推荐**：日常使用 848×480 @ 30fps。CPU 紧张时可降至 640×400。

## 优化建议

### 1. 关闭不必要的流
```
enable_color: false     # 节省 USB 带宽（VSLAM 不需要彩色）
enable_depth: false     # 节省 USB 带宽 + CPU
enable_point_cloud: false  # 节省 CPU + 网络带宽
```

### 2. 增大帧间隔阈值
```yaml
image_jitter_threshold_ms: 35.0  # 匹配 30fps 帧间隔
```
减少误报警告。

### 3. 关闭图像降噪
```yaml
enable_image_denoising: false  # 节省 GPU 计算
```
正常光照下 Gemini 335L 图像已足够干净。

### 4. 使用组件容器（非独立节点）
```python
executable="component_container"  # 单进程，共享内存
```
相比独立节点减少进程间通信开销。

### 5. Nitros 零拷贝传输
Isaac ROS 自动启用。GPU 图像数据保持在 GPU 内存中传输。

## 多相机扩展评估

| 相机数量 | 估计 CPU | 估计 GPU | 可行性 |
|---|---|---|---|
| 1（当前） | 37% | 低 | 是 |
| 2 | 55% | 中 | 是，需降低分辨率 |
| 3+ | 75%+ | 高 | 需 Orin AGX 或 Xavier AGX |

## 对比：RealSense D455 vs Gemini 335L

| 指标 | RealSense D455 | Gemini 335L |
|---|---|---|
| 红外分辨率 | 848×480 | 848×480 |
| 基线 | 95 mm | 95 mm |
| 视场角 | 86°×57° | 78°×50° |
| GPU 矫正 | 软件 (image_proc) | 硬件 (ISP) |
| CPU（矫正） | +10-15% | 0% |
| VSLAM 集成 | 良好 | 良好 |
| 价格 | ~$400 | ~$200 |

Gemini 335L 的硬件矫正相比 D455 可节省 10-15% CPU。

## 关键指标汇总

```
VSLAM 状态:           运行中（纯双目 VIO）
帧率:                 30.0 Hz（稳定）
CPU 占用:             ~37%（总计）
内存占用:             ~425 MB（VSLAM 容器）
里程计质量:            跟踪中（静态测试）
TF 树:                REP-105 合规
GPU 加速:             cuVSLAM 12.6 已激活
同步质量:             < 0.001 ms 双目漂移
```
