# Isaac ROS Visual SLAM — Setup Guide for Gemini 335L

## Architecture

```
Host (Jetson Orin NX)                    Docker (isaac_ros_dev-aarch64)
┌─────────────────────────┐              ┌──────────────────────────────┐
│ Orbbec Gemini 335L      │   DDS/ROS2   │ Isaac ROS Visual SLAM        │
│ ├─ /camera/left_ir      │──────────────→│ ├─ /visual_slam/image_0      │
│ ├─ /camera/right_ir     │  domain 30    │ ├─ /visual_slam/image_1      │
│ ├─ /camera/accel/sample │              │ ├─ cuVSLAM 12.6 (GPU)        │
│ ├─ /camera/gyro/sample  │              │ ├─ /visual_slam/tracking/*   │
│ └─ TF: camera frames    │              │ └─ TF: map→odom→base_link    │
└─────────────────────────┘              └──────────────────────────────┘
```

## Prerequisites

- Jetson Orin NX with JetPack 6.0+ (L4T r36.4)
- ROS2 Humble (host)
- Docker with nvidia-container-toolkit
- Isaac ROS Dev Docker image (`isaac_ros_dev-aarch64:latest`)
- Orbbec Gemini 335L connected via USB 3.0

## Quick Start

### 1. Launch Camera (Host)

```bash
export ROS_DOMAIN_ID=30
source /opt/ros/humble/setup.bash
source ~/workspaces/ros2_perception_nav_framework/install/setup.bash

# Launch stereo IR only (no color/depth/pointcloud to save bandwidth)
ros2 launch camera_driver camera.launch.py \
    enable_color:=false \
    enable_depth:=false \
    enable_point_cloud:=false \
    enable_colored_point_cloud:=false \
    log_level:=none
```

### 2. Launch Visual SLAM (Docker)

```bash
# Terminal 2: Start VSLAM container
docker run --rm -it --name ros2_vslam \
    --runtime=nvidia --gpus all \
    --network host --privileged \
    --ipc host --pid host \
    -e ROS_DOMAIN_ID=30 \
    -v /dev:/dev \
    -v "/home/jetson/workspaces/ros2_perception_nav_framework:/workspaces/ros2_framework:rw" \
    isaac_ros_dev-aarch64:latest \
    /bin/bash -c "
        source /opt/ros/humble/setup.bash
        python3 /workspaces/ros2_framework/scripts/vslam_bringup.py \
            --left /camera/left_ir/image_raw \
            --left-info /camera/left_ir/camera_info \
            --right /camera/right_ir/image_raw \
            --right-info /camera/right_ir/camera_info \
            --base-frame base_link
    "
```

### 3. Verify

```bash
export ROS_DOMAIN_ID=30

# Check odometry
ros2 topic echo /visual_slam/tracking/odometry

# Check TF tree
ros2 run tf2_tools view_frames

# Check status
ros2 topic echo /visual_slam/status
```

## Camera Configuration for VSLAM

Key settings in [gemini335l_params.yaml](../../config/camera/gemini335l_params.yaml):

| Parameter | Value | Reason |
|---|---|---|
| enable_left_ir | true | Stereo left input |
| enable_right_ir | true | Stereo right input |
| enable_color | false | Not needed for VSLAM |
| enable_depth | false | Not needed for VSLAM |
| enable_point_cloud | false | Save CPU/bandwidth |
| enable_frame_sync | true | Hardware stereo sync |
| time_domain | global | System clock alignment |
| left_ir_width | 848 | Native IR resolution |
| left_ir_height | 480 | |
| publish_tf | true | Camera sensor frames |

## VSLAM Parameters

Key settings in [visual_slam_params.yaml](../../config/slam/visual_slam_params.yaml):

| Parameter | Value | Reason |
|---|---|---|
| rectified_images | true | Gemini 335L HW-rectified (D=0) |
| enable_image_denoising | false | GPU performance on Orin NX |
| enable_imu_fusion | false | IMU tests pending |
| base_frame | base_link | REP-105 compliant |
| image_jitter_threshold_ms | 22.0 | Sync tolerance |
| num_cameras | 2 | Stereo pair |

## Known Issues

1. **Frame jitter warnings**: The 30Hz camera produces ~33ms intervals, exceeding the 22ms threshold. Increase `image_jitter_threshold_ms` to 35.0 for cleaner logs, or keep for strict sync validation.

2. **ROS_DOMAIN_ID mismatch**: Host and Docker must use the same ROS_DOMAIN_ID (default: 99). Use `export ROS_DOMAIN_ID=99` before all commands.

3. **TF timing**: Static transform (base_link → camera_link) and dynamic driver frames must both be available. Ensure `publish_tf: true` in camera config.

4. **GPU access**: Docker must use `--runtime=nvidia --gpus all`. Without GPU, cuVSLAM cannot initialize.
