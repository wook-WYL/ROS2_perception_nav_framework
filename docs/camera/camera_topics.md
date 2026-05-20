# Gemini 335L Camera Topics

All topics are published under the `/camera` namespace.

## Image Topics (image_transport)

| Topic | Type | Encoding | Resolution | Hz | Notes |
|-------|------|----------|------------|-----|-------|
| `/camera/color/image_raw` | Image | rgb8 | 1280×720 | 27 | RGB color image |
| `/camera/color/image_raw/compressed` | CompressedImage | JPEG | - | - | Compressed transport |
| `/camera/depth/image_raw` | Image | 16UC1 | 1280×720 (aligned) | 29.5 | Depth in mm |
| `/camera/depth/image_raw/compressedDepth` | CompressedImage | PNG | - | - | Compressed depth |
| `/camera/left_ir/image_raw` | Image | mono8 | 848×480 | 30 | Left IR (stereo reference) |
| `/camera/right_ir/image_raw` | Image | mono8 | 848×480 | 30 | Right IR |

## Camera Info

| Topic | Type | Notes |
|-------|------|-------|
| `/camera/color/camera_info` | CameraInfo | RGB intrinsics, rectification |
| `/camera/depth/camera_info` | CameraInfo | Depth intrinsics |
| `/camera/left_ir/camera_info` | CameraInfo | Left IR intrinsics, stereo calibration |
| `/camera/right_ir/camera_info` | CameraInfo | Right IR intrinsics, stereo calibration |

## Point Cloud

| Topic | Type | Frame | Notes |
|-------|------|-------|-------|
| `/camera/depth/points` | PointCloud2 | camera_depth_optical_frame | Uncolored point cloud |
| `/camera/depth_registered/points` | PointCloud2 | camera_depth_optical_frame | RGB-colored (if enabled) |

## IMU

| Topic | Type | Rate | Notes |
|-------|------|------|-------|
| `/camera/gyro/sample` | Imu | 200Hz | Angular velocity |
| `/camera/accel/sample` | Imu | 200Hz | Linear acceleration |
| `/camera/gyro/imu_info` | IMUInfo | - | Gyro metadata |
| `/camera/accel/imu_info` | IMUInfo | - | Accel metadata |

## Metadata (Gemini 335 series only)

| Topic | Type | Notes |
|-------|------|-------|
| `/camera/color/metadata` | Metadata | Frame metadata (timestamp, etc.) |
| `/camera/depth/metadata` | Metadata | Frame metadata |
| `/camera/left_ir/metadata` | Metadata | Frame metadata |
| `/camera/right_ir/metadata` | Metadata | Frame metadata |

## Diagnostic

| Topic | Type | Rate | Notes |
|-------|------|------|-------|
| `/camera/device_status` | DeviceStatus | 1Hz | Connection state, stream status, temperature |

## Isaac ROS Mapping

| Isaac ROS Node | Expected Topic | Gemini 335L Topic | Compatible? |
|---------------|---------------|-------------------|-------------|
| Visual SLAM | stereo/left/image_raw | `/camera/left_ir/image_raw` | remap needed |
| Visual SLAM | stereo/left/camera_info | `/camera/left_ir/camera_info` | remap needed |
| Visual SLAM | stereo/right/image_raw | `/camera/right_ir/image_raw` | remap needed |
| Visual SLAM | stereo/right/camera_info | `/camera/right_ir/camera_info` | remap needed |
| Visual SLAM | imu | `/camera/gyro_accel/sample` or `/camera/gyro/sample` | remap needed |
| Nvblox | depth image | `/camera/depth/image_raw` | compatible (remap) |
| Nvblox | depth camera_info | `/camera/depth/camera_info` | compatible (remap) |
| Nvblox | color image | `/camera/color/image_raw` | compatible (remap) |
| image_proc | image_raw + camera_info | `/camera/color/image_raw` + `/camera/color/camera_info` | compatible |
| Nitros | image_raw | `/camera/color/image_raw` (or `/camera/left_ir/image_raw`) | compatible |
