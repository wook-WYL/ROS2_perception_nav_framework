# Gemini 335L Launch Guide

## Launch Architecture

```
system_bringup.launch.py (top-level)
 ├── drivers/sensors_bringup.launch.py
 │    ├── Orbbec Gemini 335L node (orbbec_camera)
 │    ├── TF: base_link → camera_link (static)
 │    └── (future: RealSense, LiDAR, external IMU)
 ├── perception/perception_bringup.launch.py (after 2s)
 │    ├── Visual SLAM (after 4s)
 │    └── Nvblox (after 7s)
 ├── navigation/nav_bringup.launch.py (after 4s)
 └── control/control_bringup.launch.py (after 5s)
```

## Launch Files

| File | Purpose | Path |
|------|---------|------|
| `sensors_bringup.launch.py` | All sensors | [launch/drivers/](../../launch/drivers/sensors_bringup.launch.py) |
| `camera.launch.py` | Standalone camera | [launch/sensors/](../../launch/sensors/camera.launch.py) |

## Config Files

| File | Purpose | Path |
|------|---------|------|
| `gemini335l_params.yaml` | Camera parameters | [config/camera/](../../config/camera/gemini335l_params.yaml) |
| `camera_remap.yaml` | Topic reference | [config/camera/](../../config/camera/camera_remap.yaml) |
| `robot_params.yaml` | Robot + sensor geometry | [config/robot/](../../config/robot/robot_params.yaml) |

## Quick Start

### Method 1: Full system bringup
```bash
cd /home/jetson/workspaces/ros2_perception_nav_framework
source install/setup.bash
ros2 launch system system_bringup.launch.py
```

### Method 2: Sensors only
```bash
ros2 launch camera_driver sensors_bringup.launch.py
```

### Method 3: Standalone camera (without robot namespace)
```bash
ros2 launch camera_driver camera.launch.py camera_name:=camera
```

## Launch Arguments (sensors_bringup)

| Argument | Default | Options | Description |
|----------|---------|---------|-------------|
| `enable_orbbec` | `true` | `true/false` | Enable Gemini 335L |
| `enable_realsense` | `false` | `true/false` | Enable RealSense (fallback) |
| `enable_imu_ext` | `false` | `true/false` | Enable external IMU |
| `enable_lidar` | `false` | `true/false` | Future: LiDAR |
| `orbbec_serial` | `""` | serial string | Target specific camera |
| `orbbec_depth_preset` | `"Default"` | `Default/Hand/HighAccuracy/HighDensity/MediumDensity` | Depth quality preset |
| `use_sim_time` | `false` | `true/false` | Use simulation time |

## Launch Arguments (camera.launch.py)

See [camera.launch.py](../../launch/sensors/camera.launch.py) for full list.

Key camera-specific arguments:

| Argument | Default | Description |
|----------|---------|-------------|
| `camera_name` | `camera` | Namespace for topics |
| `enable_point_cloud` | `true` | Publish PointCloud2 |
| `enable_colored_point_cloud` | `true` | Colored point cloud |
| `depth_registration` | `true` | Align depth to color |
| `align_mode` | `HW` | Hardware/SW D2C alignment |
| `enable_imu` | `true` | Enable IMU streams |
| `enable_laser` | `true` | Enable IR projector |
| `log_level` | `none` | debug/info/warning/error/none |

## Multi-Camera Setup

For two cameras:
```bash
ros2 launch camera_driver camera.launch.py \
    camera_name:=camera_front \
    serial_number:=CL5D51N0001

ros2 launch camera_driver camera.launch.py \
    camera_name:=camera_rear \
    serial_number:=CL5D51N0002
```
