# Build & Run Guide

> 编译、启动、测试、录制、部署的完整操作手册

---

## 1. Quick Reference Card

```bash
# ── First-time setup ──
bash scripts/setup_workspace.sh    # One-time host setup
source ~/.bashrc                    # Load aliases

# ── Daily workflow ──
ros2-up                            # Start container
ros2-framework                     # Enter container shell
ros2-build                         # Build all packages
make launch-system                 # Launch full system

# ── Shutdown ──
ros2-down                          # Stop container
```

## 2. Build Flow

```mermaid
sequenceDiagram
    participant H as Host
    participant D as Docker Container
    participant C as Colcon
    participant T as Tests

    H->>H: make up (start container)
    H->>D: make shell (attach)
    D->>C: make build (colcon build)
    C->>C: 1. Build robot_msgs (interfaces)
    C->>C: 2. Build L1 packages (drivers, control, tools)
    C->>C: 3. Build L2 packages (visual_slam, nvblox, nav2)
    C->>T: make test (optional)
    T->>D: Test results

    Note over D,T: Ready to launch
```

## 3. Build Commands

### 3.1 Using Make (Recommended)

```bash
make build              # Default: RelWithDebInfo
make build-clean        # Clean rebuild + tests
make build-release      # Optimized release (-O3)
make build-debug        # Debug symbols + sanitizers
make test               # Run all tests
make test-pkg PKG=camera_driver  # Test specific package
```

### 3.2 Direct colcon

```bash
# Inside container
bash /workspaces/ros2_framework/scripts/build_all.sh

# Build arguments
bash scripts/build_all.sh --clean          # Clean build
bash scripts/build_all.sh --release        # Release build
bash scripts/build_all.sh --debug          # Debug build
bash scripts/build_all.sh --packages "visual_slam nvblox_mapping"
bash scripts/build_all.sh --no-gpu         # CPU-only build (CI)
```

### 3.3 Build Output

```
build/           ← CMake intermediate files
install/         ← Colcon install tree (sources setup.bash from here)
log/             ← Build logs per package
.ccache/         ← Compiler cache (persisted via Docker volume)
```

### 3.4 Build Performance

| Scenario | With ccache | Without |
|---|---|---|
| First build (cold) | ~5 min | ~5 min |
| Second build (warm, 1 file changed) | ~30 sec | ~4 min |
| Second build (warm, no changes) | ~2 sec | ~30 sec |

## 4. Run Commands

### 4.1 Module Launch

```bash
# Full system (all modules, staggered 0/2/4/5/6s)
make launch-system

# Individual modules
make launch-perception   # VSLAM + Nvblox
make launch-nav          # Nav2 only
make launch-sensors      # Camera drivers only

# With arguments
ros2 launch system system_bringup.launch.py \
  enable_navigation:=false \
  enable_perception:=true
```

### 4.2 Debug Launch

```bash
# RViz with pre-configured displays
make rviz

# Full system with debug logging
ros2 launch system system_bringup.launch.py \
  ros_args:='--log-level debug'

# Specific node debug
ros2 run visual_slam visual_slam_node --ros-args --log-level debug
```

### 4.3 Using docker-compose Profiles

```bash
# SLAM only
docker compose -f docker/docker-compose.yml --profile slam up

# Perception (sensors + VSLAM + Nvblox)
docker compose -f docker/docker-compose.yml --profile perception up

# Navigation
docker compose -f docker/docker-compose.yml --profile navigation up

# All services
docker compose -f docker/docker-compose.yml --profile all up

# Stop specific profile
docker compose -f docker/docker-compose.yml --profile slam down
```

## 5. Test Commands

```bash
# Run all tests
make test

# Specific package tests
make test-pkg PKG=robot_msgs

# Run with verbose output
docker compose exec robot-shell bash -c \
  "cd /workspaces/ros2_framework && colcon test --event-handlers console_direct+"

# View test results
docker compose exec robot-shell bash -c \
  "cd /workspaces/ros2_framework && colcon test-result --verbose"
```

## 6. Data Recording

```bash
# Record all topics
make record

# Record specific topics
make record-topics TOPICS="/camera/infra1/image_rect_raw /tf /odom"

# Play back a recording
make play-bag BAG=data/bags/session_20260516_120000

# Inside container — record with compression
ros2 bag record -a --compression-mode file --compression-format zstd \
  -o /workspaces/ros2_framework/data/bags/compressed_session

# Play with rate control
ros2 bag play data/bags/session --rate 0.5  # Half speed
```

## 7. RViz Verification

```bash
# Launch RViz with framework config
make rviz

# Or inside container
rviz2 -d /workspaces/ros2_framework/config/rviz/default.rviz
```

**Verify in RViz**:
1. Check TF displays green arrows for all frames
2. `/map` shows occupancy grid (if SLAM is running)
3. `/visual_slam/tracking/odometry` path shows blue trajectory
4. `/nvblox_node/mesh` shows 3D reconstruction (if enabled)
5. `/plan` shows green dashed global path
6. `/local_plan` shows yellow MPPI trajectory samples

## 8. Full Workflow: New Developer Onboarding

```bash
# Day 0: One-time setup (15 min)
cd /home/jetson/workspaces
git clone <repo-url> ros2_perception_nav_framework
cd ros2_perception_nav_framework
bash scripts/setup_workspace.sh
source ~/.bashrc

# Day 1: Build & explore
ros2-up                                    # Start container
ros2-framework                             # Enter shell
ros2-build                                 # Build (5 min)
ros2 launch drivers sensors_bringup.launch.py  # Test camera
ros2 topic list                            # See what's publishing

# Day 2: Run perception
ros2 launch perception perception_bringup.launch.py
make rviz                                  # Visualize

# Day N: Modify code
# Edit on host → Build in container → Test → Commit
vim src/perception/visual_slam/config/visual_slam_params.yaml
make build
ros2 launch visual_slam visual_slam_bringup.launch.py
```

## 9. Container Lifecycle

```mermaid
stateDiagram-v2
    [*] --> Down
    Down --> Up: make up / docker compose up
    Up --> Building: make build
    Building --> Running: make shell / make launch-system
    Running --> Running: Modify code → make build → re-launch
    Running --> Down: make down / docker compose down
    Down --> Up: Restart
    Down --> Clean: make clean-ws
    Clean --> [*]
```

## 10. Environment Variables Reference

| Variable | Where Set | Purpose |
|---|---|---|
| `ROS_DOMAIN_ID` | docker/.env | DDS partition (default 99) |
| `RMW_IMPLEMENTATION` | docker/.env | Middleware (fastrtps) |
| `FASTRTPS_DEFAULT_PROFILES_FILE` | entrypoint.sh | DDS XML path |
| `DISPLAY` | docker/.env | X11 ($DISPLAY or :0) |
| `RCUTILS_COLORIZED_OUTPUT` | Dockerfile | Colored logs (1) |
| `CCACHE_DIR` | Dockerfile.dev | ccache location |
| `CCACHE_MAXSIZE` | Dockerfile.dev | Cache size limit (10G) |

## 11. Production vs Development

| Aspect | Dev Mode | Production Mode |
|---|---|---|
| Build type | `RelWithDebInfo` | `Release` |
| Symbol level | Full debug info | Stripped |
| Sanitizers | Enabled (asan, ubsan) | Disabled |
| ccache | Enabled (10GB) | Disabled |
| Tests | Run after build | Not run |
| Logging | DEBUG / INFO | WARN / ERROR |
| Workspace mount | bind (rw) | Copy (ro) |
