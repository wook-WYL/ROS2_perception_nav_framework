# Troubleshooting Guide

> 常见问题、调试命令、性能优化

---

## 1. Quick Diagnostic Checklist

```bash
# 1. Is Docker running?
docker ps

# 2. Is the container running?
docker compose -f docker/docker-compose.yml ps

# 3. Can you enter the container?
make shell

# 4. Is ROS2 working inside the container?
ros2 topic list

# 5. Is GPU visible?
make gpu-info
```

## 2. Common Issues

### 2.1 Docker / Build Issues

| Symptom | Probable Cause | Fix |
|---|---|---|
| `docker: permission denied` | User not in `docker` group | `sudo usermod -aG docker $USER && newgrp docker` |
| `nvidia-container-runtime: not found` | nvidia-docker2 not installed | `sudo apt install nvidia-docker2 && sudo systemctl restart docker` |
| `apt-get update` fails in build | Stale apt cache in Docker | Build with `--no-cache`: `docker build --no-cache -f docker/Dockerfile.base .` |
| `colcon build` fails: `rosidl_generate_interfaces` | Missing rosidl deps | `apt install ros-humble-rosidl-default-generators` |
| `ccache: command not found` | ccache not in dev image | Rebuild dev image |
| Build hangs on CUDA linking | GPU memory exhausted | Reduce `--parallel-workers 4` |

### 2.2 DDS / Discovery Issues

| Symptom | Probable Cause | Fix |
|---|---|---|
| `ros2 topic list` shows nothing | DDS discovery failure | Check `ROS_DOMAIN_ID` consistency across containers |
| Nodes can't see each other | SHM transport enabled | Verify `fastdds.xml` has SHM disabled |
| "No transports available" | DDS XML path wrong | Check `FASTRTPS_DEFAULT_PROFILES_FILE` env var |
| Topics appear after long delay | DDS discovery timeout | Reduce `initialPeersList` scope or increase TTL |

```bash
# Verify DDS config
echo $ROS_DOMAIN_ID
echo $RMW_IMPLEMENTATION
echo $FASTRTPS_DEFAULT_PROFILES_FILE
cat $FASTRTPS_DEFAULT_PROFILES_FILE

# Force DDS reset
ros2 daemon stop && ros2 daemon start
```

### 2.3 Camera / Sensor Issues

| Symptom | Probable Cause | Fix |
|---|---|---|
| Camera not detected | USB permissions | `lsusb` — check device VID/PID |
| Camera in container but no data | `/dev` not mounted | Check `volumes: - /dev:/dev` in compose |
| Depth image is black | Emitter disabled | Set `depth_module.emitter_enabled: 1` |
| IR image flickering | Auto-exposure fighting | Set manual exposure in `realsense_params.yaml` |
| IMU not publishing | IMU disabled | Set `enable_accel: true`, `enable_gyro: true` |

```bash
# Verify camera device
lsusb | grep -i realsense

# Check camera info
rs-enumerate-devices

# Test camera in ROS2
ros2 launch realsense2_camera rs_launch.py
ros2 topic hz /camera/depth/image_rect_raw
```

### 2.4 Visual SLAM Issues

| Symptom | Probable Cause | Fix |
|---|---|---|
| VSLAM node crashes | GPU out of memory | Reduce image resolution or disable mesh |
| No odometry published | Images not synced | Check `image_sync_timeout` in VSLAM params |
| Tracking lost frequently | Low-texture environment | Adjust `localization_sensitivity` |
| Loop closure not triggered | `enable_loop_closure: false` | Set to `true` in config |
| "Invalid camera model" | Wrong calibration | Verify `camera_model: "pinhole"` and image dims |

```bash
# Check VSLAM node status
ros2 node info /visual_slam_node

# Monitor VSLAM output
ros2 topic hz /visual_slam/tracking/odometry
ros2 topic echo /visual_slam/tracking/odometry --once

# Debug VSLAM
ros2 run visual_slam visual_slam_node --ros-args --log-level debug
```

### 2.5 Nvblox Issues

| Symptom | Probable Cause | Fix |
|---|---|---|
| No mesh published | TF not available | Check `ros2 run tf2_ros tf2_echo map base_link` |
| ESDF slice empty | `esdf_mode: 0` | Set to `1` (2D) or `2` (3D) |
| High GPU memory usage | Voxel size too small | Increase `voxel_size` from 0.05 to 0.1 |
| Map drifts over time | Pose source noisy | Check VSLAM odom quality |

```bash
# Check Nvblox output
ros2 topic hz /nvblox_node/map_slice
ros2 topic echo /nvblox_node/map_slice --once

# Verify input
ros2 topic hz /camera/depth/image_rect_raw
ros2 topic hz /tf
```

### 2.6 Nav2 Issues

| Symptom | Probable Cause | Fix |
|---|---|---|
| No `/plan` published | No map received | Check `/map` topic |
| Robot doesn't move | `/cmd_vel` not published | Check controller activation |
| MPPI taking too long | `batch_size` too high | Reduce to 500 or fewer time steps |
| Costmap not updating | No pointcloud/lidar data | Check observation sources in costmap config |
| AMCL not converging | Too few particles | Increase `max_particles` to 3000 |

```bash
# Check Nav2 lifecycle
ros2 lifecycle list /controller_server

# Activate a node
ros2 lifecycle set /controller_server activate

# Check Nav2 status
ros2 topic echo /plan --once
ros2 topic hz /cmd_vel
```

### 2.7 TF Issues

| Symptom | Probable Cause | Fix |
|---|---|---|
| Map frame missing | VSLAM/AMCL not running | Start VSLAM or AMCL |
| "Lookup would require extrapolation" | TF data too old | Increase `transform_tolerance` |
| Frames disconnected | Missing static transform | Check `sensors_bringup.launch.py` |
| Multiple authorities for same frame | Two nodes publishing same transform | Check for duplicate TFs |

```bash
# Full TF diagnostics
ros2 run tf2_tools view_frames

# Monitor TF in real-time
ros2 run tf2_ros tf2_monitor

# Check specific transform
ros2 run tf2_ros tf2_echo map base_link

# Check TF rate
ros2 topic hz /tf
ros2 topic hz /tf_static
```

## 3. Performance Tuning

### 3.1 Jetson Orin NX Power Modes

```bash
# Check current power mode
sudo nvpmodel -q

# Set MAXN (full performance)
sudo nvpmodel -m 0
sudo jetson_clocks

# Check GPU/CPU freq
sudo jetson_clocks --show
```

### 3.2 ROS2 Performance Tuning

```bash
# Use intra-process communication for heavy topics
# (requires composable nodes in same container)
ros2 run rclcpp_components component_container

# Increase DDS buffer sizes (in fastdds.xml)
<sendBufferSize>2097152</sendBufferSize>
<receiveBufferSize>2097152</receiveBufferSize>

# Use CycloneDDS instead of FastDDS (alternative)
export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp
```

### 3.3 GPU Memory Management

```bash
# Monitor GPU memory
watch -n 1 nvidia-smi

# Check which process uses GPU
sudo tegrastats

# Reduce Nvblox cache sizes in nvblox_params.yaml
max_tsdf_cache_size_mb: 256   # was 512
max_esdf_cache_size_mb: 128   # was 256
```

## 4. Debug Commands Reference

```bash
# ── System Discovery ──
ros2 node list                          # All running nodes
ros2 node info /visual_slam_node        # Node details
ros2 topic list                         # All active topics
ros2 topic info /cmd_vel --verbose      # Topic details + QoS
ros2 service list                       # All available services
ros2 action list                        # All active actions

# ── Data Inspection ──
ros2 topic echo /odom --once            # One message
ros2 topic echo /odom --field pose.pose # Specific field
ros2 topic hz /camera/depth/image_rect_raw  # Publish rate
ros2 topic bw /camera/depth/color/points    # Bandwidth (MB/s)
ros2 topic delay /tf /odom              # Latency between topics
ros2 interface show robot_msgs/msg/RobotStatus  # Message definition

# ── Node Debug ──
ros2 run <pkg> <node> --ros-args --log-level debug
ros2 param list /visual_slam_node       # All parameters
ros2 param get /visual_slam_node verbosity  # Get param
ros2 param set /visual_slam_node verbosity 3  # Set param at runtime
ros2 lifecycle list /controller_server  # Lifecycle state

# ── Bag Operations ──
ros2 bag record -a -o data/bags/test    # Record all
ros2 bag info data/bags/test            # Bag metadata
ros2 bag play data/bags/test --clock    # Playback with /clock
ros2 bag play data/bags/test --topics /odom /tf  # Selective play

# ── System Health ──
ros2 topic echo /robot_status           # Robot health
ros2 run rqt_top rqt_top                # ROS2 process monitor (GUI)
ros2 run rqt_graph rqt_graph            # Node/topic graph (GUI)
ros2 wtf                                # ROS2 "what's wrong" diagnostic
```

## 5. Log File Locations

| Log | Path | Purpose |
|---|---|---|
| Build logs | `data/logs/build_*.log` | Colcon build output |
| ROS2 logs | `~/.ros/log/` (inside container) | Node runtime logs |
| Docker logs | `docker compose logs robot-shell` | Container stdout/stderr |
| System logs | `/var/log/syslog` | Host kernel/driver errors |

## 6. Getting Help

```bash
# Check package docs
ros2 pkg xml visual_slam

# ROS2 help
ros2 <command> --help
ros2 launch --help
colcon --help

# Project docs
# See docs/ directory for full documentation

# Community
# - ROS2 Discourse: https://discourse.ros.org/
# - Isaac ROS Forum: https://github.com/NVIDIA-ISAAC-ROS/isaac_ros_common/discussions
# - Nav2: https://navigation.ros.org/
```

## 7. Emergency Recovery

```bash
# Full reset — purge and rebuild
make down                           # Stop containers
make clean-ws                       # Remove build/install/log
make reset                          # Both above
rm -rf ~/.ros/log/*                 # Clear ROS2 logs
docker system prune -a --volumes    # Clean Docker (careful!)
make image-base image-dev           # Rebuild images
make up && make shell && make build # Fresh start
```
