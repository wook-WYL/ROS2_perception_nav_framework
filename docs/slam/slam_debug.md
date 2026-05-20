# Visual SLAM Debug Guide

## Quick Health Check

```bash
export ROS_DOMAIN_ID=99

# 1. Is camera publishing?
ros2 topic hz /camera/left_ir/image_raw

# 2. Is VSLAM running?
ros2 topic hz /visual_slam/tracking/odometry

# 3. Is TF correct?
ros2 run tf2_tools view_frames

# 4. Is tracking active?
ros2 topic echo /visual_slam/tracking/odometry | grep -A5 "pose:"
```

## Common Issues

### 1. No VSLAM topics visible

**Symptoms**: `ros2 topic list | grep visual_slam` returns nothing.

**Causes**:
- ROS_DOMAIN_ID mismatch between host and Docker
- VSLAM container not running
- GPU not accessible (cuVSLAM failed to init)

**Fix**:
```bash
# Check ROS_DOMAIN_ID
echo $ROS_DOMAIN_ID  # Should be 99

# Check Docker container
docker ps | grep ros2_vslam

# Check GPU in container
docker exec ros2_vslam nvidia-smi
```

### 2. No odometry output

**Symptoms**: `/visual_slam/tracking/odometry` topic exists but `ros2 topic echo` shows nothing.

**Causes**:
- VSLAM not receiving stereo images
- TF chain incomplete (can't find base_frame → optical frames)
- Camera images not arriving (encoding/format issue)
- GPU memory exhausted

**Fix**:
```bash
# Check image reception
ros2 topic hz /camera/left_ir/image_raw
ros2 topic hz /camera/right_ir/image_raw

# Check TF
ros2 run tf2_ros tf2_echo base_link camera_left_ir_optical_frame

# Check VSLAM logs
docker logs ros2_vslam
```

### 3. Frame jitter warnings

**Symptoms**: `Delta between current and previous frame [33.37ms] is above threshold [22.00ms]`

**Fix**:
```yaml
# In VSLAM params or launch args:
image_jitter_threshold_ms: 35.0
```

### 4. TF lookup failures

**Symptoms**: VSLAM error about "frame does not exist" or "extrapolation into the past".

**Causes**:
- Camera driver TF not being published (`publish_tf: false`)
- Static TF not published
- ROS_DOMAIN_ID mismatch (TF from host not visible in Docker)

**Fix**:
```bash
# Verify camera TF
ros2 run tf2_ros tf2_echo camera_link camera_left_ir_optical_frame

# Verify static TF  
ros2 run tf2_ros tf2_echo base_link camera_link
```

### 5. Low frame rate

**Symptoms**: Camera or odometry rate < 30 Hz.

**Causes**:
- USB bandwidth saturation (color + depth + IR all enabled)
- CPU throttling
- GPU contention from other processes

**Fix**:
```bash
# Disable unnecessary streams
ros2 launch camera_driver camera.launch.py \
    enable_color:=false \
    enable_depth:=false \
    enable_point_cloud:=false
```

## Debug Commands Reference

```bash
# Check all VSLAM topics
ros2 topic list | grep visual_slam

# Check odometry (real-time)
ros2 topic echo /visual_slam/tracking/odometry

# Check VSLAM status
ros2 topic echo /visual_slam/status

# Check image rates
ros2 topic hz /camera/left_ir/image_raw --window 10
ros2 topic hz /camera/right_ir/image_raw --window 10

# Check TF tree
ros2 run tf2_tools view_frames

# Check specific transform
ros2 run tf2_ros tf2_echo odom base_link

# Monitor Docker container
docker stats ros2_vslam

# Get VSLAM logs
docker logs ros2_vslam --tail 100

# Get detailed VSLAM log file
docker exec ros2_vslam cat /home/admin/.ros/log/$(ls -t /home/admin/.ros/log/ | head -1)/launch.log
```

## Restart Procedure

```bash
# 1. Kill VSLAM
docker rm -f ros2_vslam

# 2. Kill camera
pkill -f orbbec_camera_node

# 3. Restart camera
export ROS_DOMAIN_ID=99
ros2 launch camera_driver camera.launch.py \
    enable_color:=false enable_depth:=false \
    enable_point_cloud:=false log_level:=none &

# 4. Wait for camera
sleep 8

# 5. Restart VSLAM
./scripts/run_vslam_docker.sh
```
