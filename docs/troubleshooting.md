---
status: current
last_verified: 2026-07-09
verified_against: launch/system/system_bringup.launch.py + config/camera/gemini335l_params.yaml
---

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

---

## 2. Common Issues

### 2.1 Docker / Build Issues

| Symptom | Probable Cause | Fix |
|---------|---------------|-----|
| `docker: permission denied` | User not in `docker` group | `sudo usermod -aG docker $USER && newgrp docker` |
| `nvidia-container-runtime: not found` | nvidia-docker2 not installed | `sudo apt install nvidia-docker2 && sudo systemctl restart docker` |
| `apt-get update` fails in build | Stale apt cache in Docker | Build with `--no-cache`: `docker build --no-cache -f docker/Dockerfile.base .` |
| `colcon build` fails: `rosidl_generate_interfaces` | Missing rosidl deps | `apt install ros-humble-rosidl-default-generators` |
| Build hangs on CUDA linking | GPU memory exhausted | Reduce `--parallel-workers 4` |

### 2.2 DDS / Discovery Issues

| Symptom | Probable Cause | Fix |
|---------|---------------|-----|
| `ros2 topic list` shows nothing | DDS discovery failure | Check `ROS_DOMAIN_ID` consistency (should be 99) |
| Nodes can't see each other | SHM transport enabled | Verify `fastdds.xml` has SHM disabled |
| "No transports available" | DDS XML path wrong | Check `FASTRTPS_DEFAULT_PROFILES_FILE` env var |
| Camera topics visible on HOST but not in Docker | ROS_DOMAIN_ID mismatch | Ensure HOST and Docker use same `ROS_DOMAIN_ID=99` |

```bash
# Verify DDS config
echo $ROS_DOMAIN_ID        # Should be 99
echo $RMW_IMPLEMENTATION   # Should be rmw_fastrtps_cpp
echo $FASTRTPS_DEFAULT_PROFILES_FILE

# Force DDS reset
ros2 daemon stop && ros2 daemon start
```

### 2.3 Camera Issues (Orbbec Gemini 335L)

| Symptom | Probable Cause | Fix |
|---------|---------------|-----|
| Camera not detected | USB permissions / wrong port | `lsusb | grep "2bc5:0804"` — check USB 3.0 port |
| Depth image is black | Emitter disabled | Set `enable_laser: true` in camera params |
| IR image flickering | Auto-exposure fighting | Set `enable_ir_auto_exposure: false` |
| IMU not publishing | IMU disabled | Set `enable_accel: true`, `enable_gyro: true` |
| Camera works on HOST but not Docker | USB access in Docker is unreliable | **Camera driver should run on HOST**, not in Docker |

```bash
# Verify camera device
lsusb | grep -i "2bc5"

# Check camera is publishing
ros2 topic hz /camera/left_ir/image_raw
ros2 topic hz /camera/depth/image_raw

# List all camera topics
ros2 topic list | grep /camera
```

### 2.4 Visual SLAM Issues

| Symptom | Probable Cause | Fix |
|---------|---------------|-----|
| VSLAM node crashes on start | GPU out of memory | Check with `nvidia-smi`; reduce image resolution |
| No odometry published | IR stereo images not synced | Verify `enable_frame_sync: true` in camera config |
| Tracking lost frequently | Low-texture environment | Adjust localization sensitivity in VSLAM params |
| "Invalid camera model" | Wrong calibration or topic names | Verify IR topic names: `/camera/left_ir/image_raw`, `/camera/right_ir/image_raw` |
| TF not publishing | VSLAM not receiving images | `ros2 topic hz /camera/left_ir/image_raw` |

```bash
# Check VSLAM node
ros2 node info /visual_slam_node

# Monitor VSLAM output
ros2 topic hz /visual_slam/tracking/odometry
ros2 topic echo /visual_slam/tracking/odometry --once

# Check TF from VSLAM
ros2 run tf2_ros tf2_echo map base_link
```

### 2.5 Nvblox Issues

| Symptom | Probable Cause | Fix |
|---------|---------------|-----|
| No map published | TF not available | `ros2 run tf2_ros tf2_echo map base_link` (must succeed) |
| No map_slice | ESDF disabled | Ensure `enable_esdf:=true` (default) |
| High GPU memory usage | Voxel size too small | Increase `voxel_size` from 0.05 to 0.1 in nvblox params |
| Map drifts over time | Pose source noisy | Check VSLAM odom quality |

```bash
# Check Nvblox output
ros2 topic hz /nvblox_node/map_slice
ros2 topic echo /nvblox_node/map_slice --once

# Verify inputs
ros2 topic hz /camera/depth/image_raw
ros2 topic hz /tf
```

### 2.6 Nav2 Issues

| Symptom | Probable Cause | Fix |
|---------|---------------|-----|
| No `/plan` published | No `/map` received | Check costmap_bridge: `ros2 topic hz /map` |
| Robot doesn't move | `/cmd_vel` not published | Check controller lifecycle state |
| Global costmap empty | `/map` topic exists but QoS wrong | Verify TRANSIENT_LOCAL: `ros2 topic info /map --verbose` |
| Local costmap empty | No pointcloud | `ros2 topic hz /camera/depth/points` |
| MPPI taking too long | `batch_size` too high | Reduce to 500 or fewer time steps |

```bash
# Check Nav2 lifecycle
ros2 lifecycle list

# Activate a node manually
ros2 lifecycle set /controller_server activate

# Check Nav2 output
ros2 topic echo /plan --once
ros2 topic hz /cmd_vel

# Full lifecycle diagnostic
ros2 lifecycle list /controller_server
ros2 lifecycle list /planner_server
```

### 2.7 TF Issues

| Symptom | Probable Cause | Fix |
|---------|---------------|-----|
| Map frame missing | VSLAM not running | Start VSLAM first |
| "Lookup would require extrapolation" | TF data too old | Increase `transform_tolerance` in Nav2 params |
| Frames disconnected | Missing static transform | Check `sensors_bringup.launch.py` for base_link→camera_link |
| Multiple authorities for same frame | Two nodes publishing same transform | Check for duplicate TFs |

```bash
# Full TF diagnostics
ros2 run tf2_tools view_frames

# Monitor TF in real-time
ros2 run tf2_ros tf2_monitor

# Check specific transform
ros2 run tf2_ros tf2_echo map base_link

# External TF view from HOST (outside Docker)
ros2 run tf2_ros tf2_echo base_link camera_link
```

### 2.8 Costmap Bridge Issues

| Symptom | Probable Cause | Fix |
|---------|---------------|-----|
| `/map` not published | Nvblox not publishing | `ros2 topic hz /nvblox_node/map_slice` |
| `/map` QoS wrong | Bridge not running | Check: `ros2 topic info /map --verbose` should show TRANSIENT_LOCAL |
| Nav2 can't see `/map` | Topic name mismatch | Verify `map_topic:=/map` in nav2_bringup |

---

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
# Use intra-process communication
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

# Reduce Nvblox cache in nvblox params
max_tsdf_cache_size_mb: 256   # was 512
max_esdf_cache_size_mb: 128   # was 256
```

---

## 4. Debug Commands Reference

```bash
# ── System Discovery ──
ros2 node list                          # All running nodes
ros2 node info /visual_slam_node        # Node details
ros2 topic list                         # All active topics
ros2 topic info /map --verbose          # Topic details + QoS
ros2 service list                       # All available services
ros2 action list                        # All active actions

# ── Data Inspection ──
ros2 topic echo /odom --once            # One message
ros2 topic hz /camera/depth/image_raw   # Publish rate
ros2 topic bw /camera/depth/points      # Bandwidth (MB/s)
ros2 interface show robot_msgs/msg/RobotStatus  # Message definition

# ── Node Debug ──
ros2 run <pkg> <node> --ros-args --log-level debug
ros2 param list /visual_slam_node
ros2 param get /visual_slam_node verbosity
ros2 param set /visual_slam_node verbosity 3
ros2 lifecycle list /controller_server

# ── Bag Operations ──
ros2 bag record -a -o data/bags/test
ros2 bag info data/bags/test
ros2 bag play data/bags/test --clock 100

# ── System Health ──
ros2 topic echo /robot_status
ros2 run rqt_graph rqt_graph            # Node/topic graph (GUI)
```

---

## 5. Log File Locations

| Log | Path | Purpose |
|-----|------|---------|
| Build logs | `data/logs/build_*.log` | Colcon build output |
| ROS2 logs | `~/.ros/log/` (inside container) | Node runtime logs |
| Docker logs | `docker compose logs robot-shell` | Container stdout/stderr |
| System logs | `/var/log/syslog` | Host kernel/driver errors |

---

## 6. Emergency Recovery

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
