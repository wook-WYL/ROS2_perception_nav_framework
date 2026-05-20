# Navigation System Startup Guide

> Step-by-step guide to launch the complete autonomous navigation system on Jetson Orin NX

---

## 1. Deployment Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    HOST (Jetson Orin NX)                 │
│                                                         │
│  Gemini 335L ──→ orbbec_camera_node ──→ /camera/*       │
│                     (native ROS2)        topics          │
│                                                         │
│  static_transform_publisher:                             │
│    base_link → camera_link                               │
└────────────────────┬────────────────────────────────────┘
                     │ DDS (host network, ROS_DOMAIN_ID=99)
┌────────────────────┴────────────────────────────────────┐
│              DOCKER (isaac_ros_dev-aarch64)              │
│                                                         │
│  Container 1: Mapping Pipeline                          │
│   Visual SLAM (GPU) + Nvblox (GPU)                      │
│   → /tf, /nvblox_node/map_slice                         │
│                                                         │
│  Container 2: Navigation Pipeline                       │
│   costmap_bridge + Nav2 + robot_controller              │
│   → /map, /plan, /cmd_vel                               │
│                                                         │
│  Container 3: RViz2 (optional)                          │
│   Visualizes all navigation data                        │
└─────────────────────────────────────────────────────────┘
```

**Key Design**:
- Camera driver runs on HOST (needs USB access)
- VSLAM + Nvblox run in Docker (need Isaac ROS GPU libraries)
- Nav2 runs in Docker (Nav2 packages are in Isaac ROS image)
- All containers use `--network host`, communicating via DDS

---

## 2. Prerequisites Check

```bash
# Check Docker image exists
docker images | grep isaac_ros_dev-aarch64

# Check camera connection
lsusb | grep "2bc5"  # Orbbec Gemini 335L

# Check GPU available
nvidia-smi

# Check ROS2 environment
source /opt/ros/humble/setup.bash && ros2 doctor
```

---

## 3. Step-by-Step Launch

### Step 1: Camera Driver (HOST)

```bash
cd /home/jetson/workspaces/ros2_perception_nav_framework
./scripts/run_camera.sh Default true camera
```

**Verify**:
```bash
ros2 topic hz /camera/depth/points    # → ~30 Hz
ros2 topic hz /camera/depth/image_raw # → ~30 Hz
ros2 run tf2_ros tf2_echo base_link camera_link
```

### Step 2: Mapping Pipeline (Docker Container 1)

```bash
cd /home/jetson/workspaces/ros2_perception_nav_framework
./scripts/run_mapping_docker.sh --with-vslam
```

**Verify**:
```bash
ros2 run tf2_ros tf2_echo map base_link          # Must succeed
ros2 topic hz /nvblox_node/map_slice              # → ~5 Hz
ros2 topic hz /visual_slam/tracking/odometry      # → ~30 Hz
```

### Step 3: Navigation Pipeline (Docker Container 2)

```bash
cd /home/jetson/workspaces/ros2_perception_nav_framework
./scripts/run_navigation_docker.sh
```

Wait ~5 seconds for `lifecycle_manager` to auto-activate all Nav2 nodes.

**Verify**:
```bash
ros2 topic hz /map                                # → ~5 Hz
ros2 topic info /map --verbose | grep Durability  # → TRANSIENT_LOCAL
ros2 lifecycle list                                # → all active
ros2 topic hz /global_costmap/costmap_raw          # → ~0.5 Hz
ros2 topic hz /local_costmap/costmap_raw           # → ~2 Hz
```

### Step 4: RViz2 Visualization (Docker Container 3, optional)

```bash
xhost +local:docker
docker run --rm -it \
    --name ros2_rviz \
    --network host --privileged --ipc host \
    -e DISPLAY="${DISPLAY:-:0}" \
    -e NVIDIA_VISIBLE_DEVICES=all \
    -e ROS_DOMAIN_ID=99 \
    -e QT_X11_NO_MITSHM=1 \
    -v "/tmp/.X11-unix:/tmp/.X11-unix:ro" \
    -v "/home/jetson/workspaces/ros2_perception_nav_framework:/workspaces/ros2_framework:rw" \
    -v "/home/jetson/workspaces/isaac_ros-dev:/workspaces/isaac_ros-dev:ro" \
    isaac_ros_dev-aarch64:latest \
    /bin/bash -c "
        source /opt/ros/humble/setup.bash
        source /workspaces/isaac_ros-dev/install/setup.bash 2>/dev/null || true
        source /workspaces/ros2_framework/install/setup.bash 2>/dev/null || true
        rviz2 -d /workspaces/ros2_framework/config/rviz/navigation.rviz
    "
```

---

## 4. docker-compose One-Click Launch

```bash
cd /home/jetson/workspaces/ros2_perception_nav_framework

# Start specific profiles:
docker compose -f docker/docker-compose.yml --profile perception up -d  # SLAM + Nvblox
docker compose -f docker/docker-compose.yml --profile navigation up -d  # Nav2
docker compose -f docker/docker-compose.yml --profile debug up -d       # RViz

# View logs:
docker compose -f docker/docker-compose.yml logs -f

# Stop all:
docker compose -f docker/docker-compose.yml down
```

> **Note**: The camera driver should run on HOST (USB access). Use `./scripts/run_camera.sh`.

---

## 5. Sending Navigation Goals

### Method 1: RViz 2D Goal Pose (Recommended)

1. Click "2D Goal Pose" button in RViz toolbar
2. Click and drag on the map to set target position + orientation
3. Observe: green = global plan, yellow = local plan, orange = footprint

### Method 2: CLI

```bash
# Send goal (x=3.0, y=2.0, yaw=0.0)
ros2 action send_goal /navigate_to_pose nav2_msgs/action/NavigateToPose \
  "{pose: {header: {frame_id: map}, pose: {position: {x: 3.0, y: 2.0, z: 0.0}, orientation: {x: 0.0, y: 0.0, z: 0.0, w: 1.0}}}}"

# With feedback
ros2 action send_goal -f /navigate_to_pose nav2_msgs/action/NavigateToPose \
  "{pose: {header: {frame_id: map}, pose: {position: {x: 3.0, y: 2.0, z: 0.0}, orientation: {w: 1.0}}}}"
```

---

## 6. Verification Checklist

```
[ ] Camera:      ros2 topic hz /camera/depth/points           → ~30 Hz
[ ] TF:          ros2 run tf2_ros tf2_echo map base_link       → updating
[ ] VSLAM:       ros2 topic hz /visual_slam/tracking/odometry  → ~30 Hz
[ ] Nvblox Map:  ros2 topic hz /nvblox_node/map_slice          → ~5 Hz
[ ] Bridge:      ros2 topic hz /map                            → ~5 Hz
[ ] Bridge QoS:  ros2 topic info /map --verbose | grep Durability → TRANSIENT_LOCAL
[ ] Global CM:   ros2 topic hz /global_costmap/costmap_raw     → ~0.5 Hz
[ ] Local CM:    ros2 topic hz /local_costmap/costmap_raw      → ~2 Hz
[ ] Lifecycle:   ros2 lifecycle list                            → all active
[ ] Planner:     ros2 topic echo /plan --once                  → multiple poses
[ ] Controller:  ros2 topic hz /cmd_vel                        → ~20 Hz (when navigating)
```

---

## 7. Troubleshooting

| Issue | Check | Fix |
|---|---|---|
| No /map | `ros2 topic echo /nvblox_node/map_slice --once` | Start Nvblox mapping container |
| Nav2 nodes inactive | `ros2 lifecycle list` | Ensure `autostart: true` in params |
| No local costmap | `ros2 topic hz /camera/depth/points` | Enable pointcloud in camera launch |
| TF errors | `ros2 run tf2_ros tf2_echo map base_link` | Check VSLAM is publishing /tf |
| GPU errors in Docker | `nvidia-container-cli info` | Install nvidia-container-toolkit |

## 8. Shutdown

```bash
# Stop Docker containers
docker stop ros2_nav2 ros2_mapping ros2_rviz 2>/dev/null

# Stop camera (Ctrl+C in camera terminal)

# Cleanup
docker container prune
```
