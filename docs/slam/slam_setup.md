---
status: current
last_verified: 2026-07-09
verified_against: src/perception/visual_slam/launch/visual_slam_bringup.launch.py + src/perception/visual_slam/config/visual_slam_params.yaml
---

# Visual SLAM Setup Guide — Orbbec Gemini 335L

> 在 Jetson Orin NX 上搭建 Isaac ROS Visual SLAM 的完整指南

---

## 1. Architecture

```
HOST (Jetson Orin NX)                    DOCKER (ros2_framework:dev)
┌─────────────────────────┐              ┌──────────────────────────────┐
│ Orbbec Gemini 335L      │   DDS/ROS2   │ Isaac ROS Visual SLAM        │
│ ├─ /camera/left_ir      │──────────────→│ ├─ /visual_slam/image_0      │
│ ├─ /camera/right_ir     │  domain 99    │ ├─ /visual_slam/image_1      │
│ ├─ /camera/accel/sample │              │ ├─ cuVSLAM 12.6 (GPU)        │
│ └─ TF: camera frames    │              │ ├─ /visual_slam/tracking/*   │
└─────────────────────────┘              │ └─ TF: map→odom→base_link    │
                                         └──────────────────────────────┘
```

## 2. Prerequisites

- Jetson Orin NX with JetPack 6.0+
- ROS2 Humble (host)
- Docker with nvidia-container-toolkit
- Docker image: `ros2_framework:dev` (local build)
- Orbbec Gemini 335L connected via USB 3.0
- `ROS_DOMAIN_ID=99` (set in docker-compose and entrypoint)

## 3. Quick Start

### Step 1: Camera Driver (HOST)

```bash
cd /home/jetson/workspaces/ros2_perception_nav_framework
source install/setup.bash

# Launch camera with stereo IR enabled
ros2 launch camera_driver camera.launch.py \
    enable_color:=false \
    enable_depth:=false \
    enable_point_cloud:=false
```

**Verify**:
```bash
ros2 topic hz /camera/left_ir/image_raw      # → ~30 Hz
ros2 topic hz /camera/right_ir/image_raw     # → ~30 Hz
ros2 run tf2_ros tf2_echo base_link camera_link
```

### Step 2: Visual SLAM (Docker)

```bash
# Start docker container
make up && make shell

# Inside container — launch VSLAM standalone
ros2 launch visual_slam visual_slam_bringup.launch.py
```

Or with custom topic remapping:
```bash
ros2 launch visual_slam visual_slam_bringup.launch.py \
    image_topic_left:=/camera/left_ir/image_raw \
    image_topic_right:=/camera/right_ir/image_raw
```

### Step 3: Verify

```bash
# Check odometry
ros2 topic echo /visual_slam/tracking/odometry --once

# Check TF tree
ros2 run tf2_tools view_frames

# Verify map→odom→base_link chain
ros2 run tf2_ros tf2_echo map base_link
```

## 4. Camera Configuration for VSLAM

Key settings in [gemini335l_params.yaml](../../config/camera/gemini335l_params.yaml):

| Parameter | Value | Reason |
|-----------|-------|--------|
| `enable_left_ir` | `true` | Stereo left input |
| `enable_right_ir` | `true` | Stereo right input |
| `enable_color` | `false` | Not needed for VSLAM |
| `enable_depth` | `false` | Not needed for VSLAM |
| `enable_point_cloud` | `false` | Save CPU/bandwidth |
| `enable_frame_sync` | `true` | Hardware stereo sync |
| `time_domain` | `global` | System clock alignment |
| `publish_tf` | `true` | Camera sensor frames |

## 5. VSLAM Parameters

Key settings in [visual_slam_params.yaml](../../src/perception/visual_slam/config/visual_slam_params.yaml):

| Parameter | Value | Reason |
|-----------|-------|--------|
| `rectified_images` | `true` | Gemini 335L HW-rectified |
| `enable_image_denoising` | `false` | GPU performance on Orin NX |
| `enable_imu_fusion` | `false` | IMU tests pending |
| `base_frame` | `base_link` | REP-105 compliant |
| `map_frame` | `map` | World frame |
| `odom_frame` | `odom` | Odometry frame |
| `num_cameras` | `2` | Stereo pair |

## 6. Running as Part of Full System

```bash
# Inside Docker container — launch everything
ros2 launch system system_bringup.launch.py

# Or perception only
ros2 launch perception perception_bringup.launch.py

# Disable VSLAM if only testing Nvblox
ros2 launch perception perception_bringup.launch.py enable_vslam:=false
```

> **完整系统启动指南**: [navigation/startup_guide.md](../navigation/startup_guide.md)

## 7. Known Issues

1. **Frame sync jitter**: The 30Hz camera produces ~33ms intervals. The VSLAM `image_jitter_threshold_ms: 22.0` may cause warnings. Increase to 35.0 for cleaner logs, or keep for strict sync validation.

2. **ROS_DOMAIN_ID mismatch**: HOST camera driver and Docker container must use the same `ROS_DOMAIN_ID`. Default is **99**. Verify with `echo $ROS_DOMAIN_ID`.

3. **GPU access**: Docker must use `--gpus all` (configured in docker-compose.yml). Without GPU, cuVSLAM cannot initialize. Verify with `nvidia-smi` inside container.

4. **Topic name mismatch**: The `visual_slam_bringup.launch.py` defaults to `/camera/infra1/image_rect_raw` and `/camera/infra2/image_rect_raw` (RealSense style). With Gemini 335L, use `image_topic_left:=/camera/left_ir/image_raw` and `image_topic_right:=/camera/right_ir/image_raw`.

## 8. Verification Checklist

- [ ] Camera publishing IR stereo: `ros2 topic hz /camera/left_ir/image_raw` → ~30 Hz
- [ ] TF static present: `ros2 run tf2_ros tf2_echo base_link camera_link`
- [ ] VSLAM running: `ros2 node info /visual_slam_node`
- [ ] Odometry publishing: `ros2 topic hz /visual_slam/tracking/odometry` → ~30 Hz
- [ ] TF chain complete: `ros2 run tf2_ros tf2_echo map base_link`
- [ ] No CUDA errors in VSLAM logs
