# Nvblox Setup Guide — Gemini 335L + Isaac ROS Visual SLAM

## Architecture

```
Host (Jetson Orin NX)                    Docker (isaac_ros_dev-aarch64)
┌─────────────────────────┐              ┌──────────────────────────────┐
│ Orbbec Gemini 335L      │   DDS/ROS2   │ Isaac ROS Visual SLAM       │
│ ├─ Stereo IR (848x480)  │──────────────→│ ├─ cuVSLAM 12.6 (GPU)       │
│ ├─ Depth (848x480 Y16)  │              │ │ ├─ /tf (map→odom→base)    │
│ ├─ Color (1280x720)     │  domain 30    │ │ └─ /visual_slam/tracking/*│
│ ├─ IMU (200Hz)          │              │ │                           │
│ └─ TF: camera frames    │              │ Nvblox (GPU)                │
└─────────────────────────┘              │ ├─ TSDF Layer (5cm voxels)  │
                                         │ ├─ ESDF Slice (2D)          │
                                         │ ├─ Occupancy Grid           │
                                         │ └─ Mesh                     │
                                         └──────────────────────────────┘
```

## Prerequisites

- Jetson Orin NX with JetPack 6.0+ (L4T r36.4)
- ROS2 Humble (host + Docker)
- Docker with `nvidia-container-toolkit`
- Isaac ROS Dev Docker image (`isaac_ros_dev-aarch64:latest`)
- Orbbec Gemini 335L connected via USB 3.0

## Verified Software Versions

| Component | Version |
|-----------|---------|
| isaac_ros_nvblox | 3.2.5 |
| nvblox_ros | 3.2.5 |
| isaac_ros_visual_slam | 12.6 (cuVSLAM) |
| ROS2 | Humble |
| JetPack | 6.0 (L4T r36.4) |

## Quick Start

### 1. Launch Camera (Host)

```bash
export ROS_DOMAIN_ID=30
source /opt/ros/humble/setup.bash
source install/setup.bash

# Launch with depth enabled (required for Nvblox)
ros2 launch camera_driver camera.launch.py \
    enable_point_cloud:=false \
    enable_colored_point_cloud:=false \
    log_level:=none
```

### 2. Launch Mapping Pipeline (Docker)

```bash
export ROS_DOMAIN_ID=30
./scripts/run_mapping_docker.sh
```

This launches both Visual SLAM and Nvblox in a shared component container.

### 3. Launch Nvblox Only (VSLAM already running)

```bash
./scripts/run_nvblox_docker.sh
```

### 4. Launch with Debug Output

```bash
./scripts/run_mapping_docker.sh --with-vslam --debug
```

### 5. Visualize in RViz

```bash
rviz2 -d config/rviz/nvblox.rviz
```

## GPU Configuration

On Jetson Orin NX, Docker MUST use:
- `--runtime=nvidia`
- `--gpus all`

Without these flags, Nvblox will fail with:
```
Failed to load library: libcuda.so.1: file too short
```

## ROS_DOMAIN_ID

The host and Docker must use the same `ROS_DOMAIN_ID`. Default: 30.

Check current: `echo $ROS_DOMAIN_ID`
Set: `export ROS_DOMAIN_ID=30`

## Key Configuration Files

| File | Purpose |
|------|---------|
| `config/nvblox/nvblox_base.yaml` | Core Nvblox parameters |
| `config/nvblox/nvblox_gemini335l.yaml` | Gemini 335L specialization |
| `config/nvblox/tsdf.yaml` | TSDF voxel parameters |
| `config/nvblox/esdf.yaml` | ESDF distance field parameters |
| `scripts/launch_nvblox.py` | Self-contained Python launcher |

## Nvblox Parameters Summary

| Parameter | Value | Reason |
|-----------|-------|--------|
| voxel_size | 0.05m | Balance detail vs memory on Orin NX |
| integrate_depth_rate_hz | 30 | Match camera depth rate |
| update_esdf_rate_hz | 10 | Real-time planning update |
| esdf_mode | 2d | Nav2 costmap input |
| mapping_type | static_tsdf | Static environment mapping |
| max_integration_distance_m | 5.0 | Matches depth sensor range |
| truncation_distance_vox | 4.0 | 0.2m truncation band |
| use_color | false | Save GPU memory |
| use_lidar | false | Not used |
| global_frame | map | From VSLAM TF |
| robot_frame | base_link | Robot base |
| map_clearing_frame_id | camera_link | Camera mount position |

## Verified Topics

After successful launch, the following topics should be visible:

```bash
# Nvblox output
/nvblox_node/tsdf_layer           # TSDF voxel layer
/nvblox_node/static_esdf_pointcloud  # ESDF 2D slice
/nvblox_node/mesh                 # 3D mesh
/nvblox_node/static_map_slice     # Distance map slice
/nvblox_node/static_occupancy_grid  # Occupancy grid
/nvblox_node/combined_occupancy_grid # Combined occupancy

# VSLAM output
/visual_slam/tracking/odometry    # Visual odometry
/visual_slam/tracking/slam_path   # SLAM trajectory
/visual_slam/tracking/vo_path     # VIO path

# TF
/tf                               # Dynamic transforms (VSLAM + camera)
/tf_static                        # Static transforms (base_link → camera_link)
```

## Troubleshooting

### "Lookup transform failed for frame camera_link"
This means VSLAM is not running or not yet initialized. Wait for VSLAM to publish `map→odom→base_link` TF.

### "Failed to load library libnvblox_ros_lib.so"
CUDA drivers not accessible. Ensure `--runtime=nvidia --gpus all` in Docker command.

### "Delta between current and previous frame above threshold"
Normal at startup. First frames after initialization have timing jitter. Stabilizes within seconds.

### No nvblox topics published
Check:
1. Camera depth topic: `ros2 topic info /camera/depth/image_raw`
2. TF tree: `ros2 run tf2_tools view_frames`
3. GPU access: Nvblox logs should show "Adding Layer" messages
