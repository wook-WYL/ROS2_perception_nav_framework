# Mapping Debug Guide — Nvblox + VSLAM Troubleshooting

## Quick Diagnostics

### 1. Check Pipeline Status
```bash
export ROS_DOMAIN_ID=30

# Check all mapping-related topics
ros2 topic list | grep -E "nvblox|visual_slam/tracking"

# Expected output:
# /nvblox_node/tsdf_layer
# /nvblox_node/color_layer
# /nvblox_node/static_esdf_pointcloud
# /nvblox_node/mesh
# /nvblox_node/static_map_slice
# /nvblox_node/static_occupancy_grid
# /visual_slam/tracking/odometry
# /visual_slam/tracking/vo_path
# /visual_slam/tracking/slam_path
```

### 2. Check TF Tree
```bash
# View complete TF tree
ros2 run tf2_tools view_frames

# Required chain: map → odom → base_link → camera_link

# Check TF rate
ros2 topic hz /tf
# Expected: ~30 Hz
```

### 3. Check Depth Input
```bash
# Verify depth is publishing
ros2 topic hz /camera/depth/image_raw
# Expected: ~30 Hz

# Check encoding (MUST be 16UC1 or 32FC1)
ros2 topic echo /camera/depth/image_raw --once | grep encoding
# Expected: encoding: 16UC1

# Check if Nvblox is subscribed
ros2 topic info /camera/depth/image_raw
# Expected: Subscription count: 1
```

### 4. Check Nvblox Output
```bash
# Check ESDF pointcloud
ros2 topic echo /nvblox_node/static_esdf_pointcloud --once | head -5
# Expected: frame_id: map

# Check occupancy grid
ros2 topic echo /nvblox_node/static_occupancy_grid --once | head -10
```

## Common Issues & Solutions

### Issue: "Failed to load library" (CUDA error)
```
[ERROR] Failed to load library: libcuda.so.1: file too short
```
**Cause**: Docker launched without `--runtime=nvidia`
**Fix**: Add `--runtime=nvidia --gpus all` to docker run command

### Issue: "Lookup transform failed for frame camera_link"
```
[INFO] Lookup transform failed for frame camera_link. Layer pointclouds not published
```
**Cause 1**: Visual SLAM not running
**Fix 1**: Launch VSLAM first or use `--with-vslam` flag

**Cause 2**: VSLAM not yet initialized (first frames)
**Fix 2**: Wait 5-10 seconds for VSLAM to initialize and publish TF

**Cause 3**: static_transform_publisher not running
**Fix 3**: Check camera launch includes the static TF publisher:
```bash
ros2 topic info /tf_static
ros2 run tf2_ros tf2_echo base_link camera_link
```

### Issue: No depth subscription
```
ros2 topic info /camera/depth/image_raw
# Subscription count: 0
```
**Cause**: Nvblox can't find or connect to depth topic
**Fix**: Verify topic name remapping:
```bash
# Check Nvblox node subscriptions
ros2 node info /nvblox_node | grep -A5 Subscribers
```

### Issue: VSLAM frame jitter warnings
```
[WARN] Delta between current and previous frame [66.745856 ms] is above threshold [35.000000 ms]
```
**Cause**: Camera produces frames at 30Hz (~33ms interval), but startup frames may arrive delayed
**Fix**: Increase jitter threshold to 50ms or ignore (harmless after stabilization)

### Issue: Map not updating (static ESDF empty)
**Cause 1**: Robot not moving (no new depth views)
**Fix 1**: Move the robot or camera to generate new viewpoints

**Cause 2**: esdf_slice_height wrong for robot setup
**Fix 2**: Check and adjust ESDF slice height parameters:
```yaml
static_mapper:
  esdf_slice_height: 0.0       # Ground plane
  esdf_slice_min_height: -0.1
  esdf_slice_max_height: 0.3
```

### Issue: High GPU memory usage
**Symptom**: nvblox_node crashes or system becomes unresponsive
**Fix**: Reduce voxel resolution or integration range:
```bash
python3 launch_nvblox.py --voxel-size 0.10
```

### Issue: TF timing errors
```
[WARN] Lookup would require extrapolation into the future
```
**Cause**: Camera timestamps ahead of TF buffer
**Fix**: Ensure `time_domain: global` in camera config and VSLAM uses same clock

## Debug Launch

For verbose output, launch with debug mode:
```bash
# Inside Docker
python3 /workspaces/ros2_framework/scripts/launch_nvblox.py --with-vslam --debug
```

Debug mode enables:
- Console rate printing (every 5s)
- Timing statistics
- Queue drop warnings
- Delay diagnostics

## Log Inspection

### Nvblox Logs
Look for these key messages:
- `"Started up nvblox node in frame map"` — Initialization success
- `"Adding Layer with type: ... TsdfVoxel"` — GPU layer created
- `"Subscribing input topics"` — Topic connections established
- `"Layer pointclouds not published"` — Missing TF (see above)

### VSLAM Logs
Look for:
- `"cuVSLAM tracker was successfully initialized"` — VSLAM ready
- `"Initializing cuVSLAM"` — GPU warmup
- Frame jitter warnings — Normal at startup

## RViz Debug View

Launch RViz with Nvblox config:
```bash
rviz2 -d config/rviz/nvblox.rviz
```

What to check:
1. **TSDF Layer** (NvbloxVoxelBlockLayer): Should show colored voxel blocks around the camera
2. **ESDF Slice** (PointCloud2): Rainbow-colored horizontal slice at ground level
3. **TF frames**: map, odom, base_link, camera_link should all be visible
4. **Workspace Bounds**: Green wireframe showing Nvblox workspace
5. **SLAM Path**: Blue trajectory line showing camera movement

If TSDF is empty:
- Move the camera slowly in a translation motion
- Ensure adequate lighting (IR needs texture)
- Check depth image is not all zeros

## System Health Check

```bash
# CPU
htop

# GPU (Jetson)
tegrastats

# Memory
free -h

# Disk
df -h
```
