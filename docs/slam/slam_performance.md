# Visual SLAM Performance Report — Gemini 335L + Jetson Orin NX

## Test Environment

| Component | Detail |
|---|---|
| Platform | Jetson Orin NX 16GB |
| JetPack | 6.0 (L4T r36.4) |
| GPU | Orin (nvgpu), CUDA 12.6 |
| Docker | isaac_ros_dev-aarch64:latest |
| cuVSLAM | 12.6 |
| ROS2 | Humble |
| Camera | Orbbec Gemini 335L, USB 3.2 |

## Resource Usage

### Process-Level

| Process | CPU | MEM | Location |
|---|---|---|---|
| `orbbec_camera_node` | 17.4% | 0.6% | Host |
| `component_container` (VSLAM) | 19.4% | 3.3% | Docker |
| **Total CPU** | **~37%** | **~4%** | |
| **Total RAM (VSLAM container)** | — | 424.6 MiB | Docker |

### GPU

| Metric | Value |
|---|---|
| NVIDIA driver | 540.4.0 |
| CUDA version | 12.6 |
| GPU utilization | Not available (Orin iGPU limitation) |
| cuVSLAM warmup | 0.108s |

## Frame Rates

| Stream | Target | Actual | Status |
|---|---|---|---|
| Left IR (848×480) | 30 fps | 29.9-30.1 fps | Stable |
| Right IR (848×480) | 30 fps | 29.9-30.1 fps | Stable |
| VSLAM odometry | 30 fps | 29.9-30.1 fps | Stable |
| TF (VSLAM) | 30 fps | 30.0 fps | Stable |
| TF (driver, all frames) | 30 fps | 85-104 fps (burst) | Stable |

## Latency

| Pipeline Stage | Approximate Latency |
|---|---|
| Camera capture → ROS2 publish | ~1-2 ms |
| Host → Docker DDS | < 1 ms |
| Nitros GPU transfer | < 0.5 ms |
| cuVSLAM processing | ~30 ms (one frame) |
| Total end-to-end | ~33 ms (1 frame) |

## Recommended Resolution

| Resolution | fps | GPU Load (est.) | Quality | Recommendation |
|---|---|---|---|---|
| 848×480 | 30 | Medium | Best | **Current** — good balance |
| 640×400 | 30 | Low | Good | Power-saving mode |
| 640×480 | 30 | Medium | Good | Alternative |
| 424×240 | 60 | Medium-Low | Fair | High-speed mode |
| 1280×720 | 15 | High | Excellent | For mapping quality (reduced fps) |

**Recommended**: 848×480 @ 30fps for general use. Reduce to 640×400 for CPU-constrained scenarios.

## Optimization Tips

### 1. Disable Unnecessary Streams
```
enable_color: false     # Save USB bandwidth (RGB not used by VSLAM)
enable_depth: false     # Save USB bandwidth + CPU
enable_point_cloud: false  # Save CPU + network bandwidth
```

### 2. Increase Image Jitter Threshold
```yaml
image_jitter_threshold_ms: 35.0  # Match 30fps frame interval
```
Reduces false-positive warnings.

### 3. Disable Image Denoising
```yaml
enable_image_denoising: false  # Save GPU compute
```
Gemini 335L images are already clean at normal lighting.

### 4. Use Component Container (Not Standalone)
```python
executable="component_container"  # Single process, shared memory
```
Reduces IPC overhead vs. standalone nodes.

### 5. Nitros Zero-Copy Transport
Automatically enabled by Isaac ROS. GPU images stay in GPU memory.

## Scaling for Multi-Camera

| Cameras | Est. CPU | Est. GPU | Feasibility |
|---|---|---|---|
| 1 (current) | 37% | Low | Yes |
| 2 | 55% | Medium | Yes, with reduced resolution |
| 3+ | 75%+ | High | Needs Orin AGX or Xavier AGX |

## Comparison: RealSense D455 vs Gemini 335L

| Metric | RealSense D455 | Gemini 335L |
|---|---|---|
| Resolution (IR) | 848×480 | 848×480 |
| Baseline | 95 mm | 95 mm |
| FOV | 86°×57° | 78°×50° |
| GPU rectification | Software (image_proc) | Hardware (ISP) |
| CPU (rectification) | +10-15% | 0% |
| VSLAM integration | Good | Good |
| Cost | ~$400 | ~$200 |

The Gemini 335L's hardware rectification saves 10-15% CPU vs D455.

## Key Metrics Summary

```
VSLAM Status:        RUNNING (stereo-only VIO)
Frame Rate:          30.0 Hz (stable)
CPU Usage:           ~37% (total)
RAM Usage:           ~425 MB (VSLAM container)
Odom Quality:        Tracking (stationary test)
TF Tree:             REP-105 compliant
GPU Acceleration:    cuVSLAM 12.6 active
Sync Quality:        < 0.001 ms stereo drift
```
