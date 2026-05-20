# Gemini 335L Debugging Guide

## Quick Diagnostics

```bash
# Automated full test
./scripts/test_camera.sh

# Topic inspection
./scripts/check_camera_topics.sh list
./scripts/check_camera_topics.sh all

# TF validation
./scripts/check_camera_tf.sh check
```

## Common Issues

### 1. Camera not detected

**Symptom:** `No device found` in driver output.

**Check:**
```bash
lsusb | grep -i orbbec
# Should show: 2bc5:0804 Orbbec...
lsusb -t | grep 5000M
# Should show SuperSpeed
```

**Fix:**
- Ensure USB 3.0 (blue) port
- Try different cable (must be USB 3.0 rated)
- Reset USB: `sudo uhubctl -l 2-1 -a 0 && sleep 2 && sudo uhubctl -l 2-1 -a 1`

### 2. No topics published

**Symptom:** Node starts but `ros2 topic list` shows nothing.

**Check:**
```bash
ros2 topic list | grep camera
ros2 node info /camera/ob_camera_node
```

**Fix:**
- Check USB bandwidth: `cat /sys/kernel/debug/usb/devices | grep -A5 Orbbec`
- Reduce resolution or framerate
- Disable unused streams (right_ir, point_cloud)

### 3. Low frame rate (< 15 Hz)

**Symptom:** `ros2 topic hz` shows < 15 Hz.

**Check:**
```bash
# Check if on USB 2.0
lsusb -t
# 480M = USB 2.0, 5000M = USB 3.0
```

**Fix:**
- Move to USB 3.0 port
- Disable colored point cloud (high CPU)
- Disable unused streams
- Switch to `uvc_backend:=v4l2` (may help on some systems)

### 4. Depth image is all zeros / black

**Symptom:** Depth image is blank.

**Check:**
```bash
ros2 topic echo /camera/depth/image_raw --once --field encoding
# Should be "16UC1"
```

**Fix:**
- Ensure laser is on: `enable_laser:=true`
- Check depth range: objects must be within 0.35m – 4.5m
- Indoors: disable `enable_hdr_merge`
- Check depth preset: try `HighAccuracy` for static scenes

### 5. Isaac ROS Visual SLAM rejects images

**Symptom:** Visual SLAM logs "unsupported encoding" or crashes.

**Likely issue:** IR image encoding mismatch.

**Check:**
```bash
ros2 topic echo /camera/left_ir/image_raw --once | grep encoding
# Must be: mono8
```

**Fix:**
If encoding is `Y8` or `8UC1`, use `image_proc` to convert:
```bash
ros2 run image_proc image_proc --ros-args \
    -r /image_raw:=/camera/left_ir/image_raw \
    -r /camera_info:=/camera/left_ir/camera_info
```

### 6. Point cloud is sparse or empty

**Symptom:** `/camera/depth/points` has very few points.

**Fix:**
- Check object distance (0.35m min for Gemini 335L)
- Enable noise removal filter
- Increase laser power
- Try `depth_preset:=HighDensity`

## Performance Tuning for Jetson Orin NX

### Maximum performance config
```yaml
color_width: 640
color_height: 480
color_fps: 30
depth_width: 640
depth_height: 400
depth_fps: 30
enable_left_ir: true
enable_right_ir: true
enable_point_cloud: false           # Disable if not needed
enable_colored_point_cloud: false   # Very CPU-intensive
enable_accel: false                 # Only if SLAM uses IMU
enable_gyro: false                  # Only if SLAM uses IMU
```

### Minimal config (SLAM only)
```yaml
enable_color: false
enable_depth: true
enable_left_ir: true
enable_right_ir: true
enable_point_cloud: false
enable_colored_point_cloud: false
enable_accel: true
enable_gyro: true
enable_ldp: false
```
