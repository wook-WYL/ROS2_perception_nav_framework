# Isaac ROS Compatibility Analysis — Gemini 335L

## Summary

The Gemini 335L is **partially compatible** with Isaac ROS modules.
The stereo IR images require encoding conversion and remapping to match
Isaac ROS expectations. With proper remapping and a conversion node,
the camera can serve as input for Visual SLAM, Nvblox, and Nav2.

## Compatibility Matrix

| Isaac ROS Module | Status | Issues | Mitigation |
|-----------------|--------|--------|------------|
| **Visual SLAM** (stereo) | Compatible | IR encoding (Y8→mono8), topic naming, resolution mismatch | Add remap + encoding conversion |
| **Visual SLAM** (RGB-D) | Compatible | Topic naming | Remap only |
| **Nvblox** | Compatible | Topic naming | Remap only |
| **image_proc** | Compatible | — | Remap only |
| **Nitros** (DNN stereo) | Compatible | IR encoding | Conversion node |
| **stereo_image_proc** | Compatible | IR encoding, topic naming | Remap + conversion |

## Detailed Analysis

### 1. Isaac ROS Visual SLAM (Stereo VIO)

**Expected inputs:**
```
stereo_camera/left/image_raw     (sensor_msgs/Image, encoding: mono8)
stereo_camera/left/camera_info   (sensor_msgs/CameraInfo)
stereo_camera/right/image_raw    (sensor_msgs/Image, encoding: mono8)
stereo_camera/right/camera_info  (sensor_msgs/CameraInfo)
imu                              (sensor_msgs/Imu)
```

**Gemini 335L outputs:**
```
/camera/left_ir/image_raw        (Y8 — NOT mono8!)
/camera/left_ir/camera_info       ✓
/camera/right_ir/image_raw        (Y8 — NOT mono8!)
/camera/right_ir/camera_info      ✓
/camera/gyro_accel/sample         ✓ (if sync output enabled)
```

**Key Issue 1: IR Encoding** — RESOLVED
The driver publishes IR images with `mono8` encoding (verified). Isaac ROS Visual SLAM requires `mono8`. Fully compatible.

**Key Issue 2: Resolution**
- Visual SLAM config defaults to 848×480
- Gemini 335L defaults to 848×480 for IR, 1280×720 for color
- Match! No resolution change needed in visual_slam_params.yaml for IR

**Key Issue 3: Camera Info — Rectification**
The Orbbec driver publishes camera_info with calibration data read from the device. The D (distortion) and R (rectification) matrices must be verified for correctness.

### 2. Nvblox

**Expected inputs:**
```
/camera/depth/image_raw           (sensor_msgs/Image, 16UC1)
/camera/depth/camera_info         (sensor_msgs/CameraInfo)
/camera/color/image_raw (opt)     (sensor_msgs/Image, RGB8)
/camera/color/camera_info (opt)   (sensor_msgs/CameraInfo)
```

**Gemini 335L outputs:**
```
/camera/depth/image_raw           ✓ (16UC1 or mono16)
/camera/depth/camera_info         ✓
/camera/color/image_raw           ✓ (RGB8 or YUYV)
/camera/color/camera_info         ✓
```

Compatibility is excellent for Nvblox.

### 3. Timestamp Synchronization

**Requirement:** Visual SLAM requires hardware-synchronized stereo pairs with matching timestamps.

The Gemini 335L with `enable_frame_sync: true` delivers hardware-synced frames. The `enable_sync_host_time: true` parameter aligns device timestamps with system clock.

### 4. Camera Calibration Quality

The Orbbec driver reads camera intrinsics/extrinsics from device firmware. However:
- Distortion model may differ from `plumb_bob` (5-param) used by Isaac ROS
- Verify D vector length (should be 5 for plumb_bob)
- Stereo rectification matrices (R, P) must be verified

## Conversion Layer

### Option A: Remap + image_proc (Recommended for most cases)

```python
# Launch file fragment for Isaac ROS Visual SLAM integration
Node(
    package="image_proc",
    executable="image_proc",
    name="left_ir_rect",
    namespace="stereo_camera/left",
    remappings=[
        ("image_raw", "/camera/left_ir/image_raw"),
        ("camera_info", "/camera/left_ir/camera_info"),
    ],
),
Node(
    package="image_proc",
    executable="image_proc",
    name="right_ir_rect",
    namespace="stereo_camera/right",
    remappings=[
        ("image_raw", "/camera/right_ir/image_raw"),
        ("camera_info", "/camera/right_ir/camera_info"),
    ],
),
```

### Option B: Custom encoding converter (NOT NEEDED — encoding is already mono8)

### Option C: Direct remap (if Isaac ROS tolerates Y8)

Some versions of Isaac ROS Visual SLAM accept Y8 as equivalent to mono8. Test before adding conversion nodes:

```bash
ros2 launch isaac_ros_visual_slam isaac_ros_visual_slam.launch.py \
    left_image_topic:=/camera/left_ir/image_raw \
    left_camera_info_topic:=/camera/left_ir/camera_info \
    right_image_topic:=/camera/right_ir/image_raw \
    right_camera_info_topic:=/camera/right_ir/camera_info
```

## Recommended Config for GEMINI 335L + Isaac ROS

```yaml
# Visual SLAM parameters to adjust for Gemini 335L
input_image_width: 640              # Match camera default
input_image_height: 480             # Match camera default (or 400)
horizontal_stereo_camera: true      # Gemini 335L is horizontal
enable_imu: true                    # Use built-in IMU
imu_rate_hz: 200.0
```

## TF Compatibility

| TF Frame (Gemini 335L) | Isaac ROS Expected | Status |
|------------------------|-------------------|--------|
| `camera_link` | `camera_link` | Match |
| `camera_left_ir_optical_frame` | `camera_infra1_optical_frame` | Different name — remap or update Isaac ROS |
| `camera_right_ir_optical_frame` | `camera_infra2_optical_frame` | Different name |
| `base_link` | `base_link` | Match |

## Nitros Compatibility

For Nitros (GPU-accelerated image processing):
- Color images (RGB8): Directly compatible via Nitros image transport
- IR images: May need encoding conversion (Y8 is GPU-friendly but must check Nitros plugin)
- Depth images (16UC1): Compatible with Nitros depth plugins
