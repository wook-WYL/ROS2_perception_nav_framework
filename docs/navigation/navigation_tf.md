# Navigation TF Tree

> Nav2 导航所需的 TF 坐标系树 — 验证与调试

---

## 1. Required TF Tree (REP-105)

```
map (world-fixed, slow correction)
 └── odom (smooth drift, fast update)
      └── base_link (robot center)
           ├── camera_link (depth sensor)
           │    └── camera_depth_optical_frame
           │    └── camera_left_ir_optical_frame
           │    └── camera_right_ir_optical_frame
           └── base_footprint (ground projection)
```

## 2. Nav2 TF Requirements

| Transform | Publisher | Rate | Nav2 Use |
|---|---|---|---|
| `map → odom` | Visual SLAM | ~1 Hz | Global → Local frame correction |
| `odom → base_link` | Visual SLAM | ~30 Hz | Robot pose in odom frame |
| `base_link → camera_link` | static_transform_publisher | static | Sensor mounting |
| `camera_link → camera_depth_optical_frame` | Camera driver | 30 Hz | Depth data frame |

## 3. Verification Commands

### 3.1 Check Full Chain

```bash
# Verify map → base_link is available
ros2 run tf2_ros tf2_echo map base_link

# Expected output:
# At time <t>
# - Translation: [x, y, z]
# - Rotation: in Quaternion [...]
```

### 3.2 Check Rate

```bash
# TF rate should be >= 20 Hz
ros2 topic hz /tf

# Static transforms
ros2 topic info /tf_static
```

### 3.3 Check Delay

```bash
# View TF tree structure
ros2 run tf2_tools view_frames
# Opens frames.pdf

# Monitor TF timing
ros2 run tf2_ros tf2_monitor
```

### 3.4 Check Frame Conflicts

```bash
# List all frames in the TF buffer
ros2 run tf2_ros tf2_echo map base_link --timeout 1

# Check for duplicate frame authorities
ros2 topic info /tf --verbose
```

## 4. Automated Verification

```bash
# Run full TF verification
./scripts/verify_nav_tf.sh
```

## 5. Common TF Issues & Fixes

### 5.1 Missing map → odom

**Symptom**: `Lookup would require extrapolation into the past`

**Cause**: Visual SLAM not publishing map→odom transform (loop closure not yet triggered)

**Fix**: Move robot to create loop closure, or initialize VSLAM with known pose

### 5.2 Stale TF

**Symptom**: `Lookup would require extrapolation into the future`

**Cause**: TF timestamps from different sources are unsynchronized

**Fix**: 
```bash
# Check clock synchronization
ros2 topic echo /tf --once | grep stamp
# All stamps should be within ~50ms of each other
```

### 5.3 Frame ID Mismatch

**Symptom**: Nav2 cannot find `base_link` transform

**Cause**: Costmap `robot_base_frame` doesn't match TF tree

**Fix**: Verify in `nav2_params.yaml`:
```yaml
global_costmap:
  robot_base_frame: "base_link"   # Must match /tf
  global_frame: "map"             # Must match /tf

local_costmap:
  robot_base_frame: "base_link"   # Must match /tf
  global_frame: "odom"            # Must match /tf
```

### 5.4 odom Drift

**Symptom**: Robot gradually drifts on map

**Cause**: VIO drift accumulation (no loop closure)

**Fix**: 
- Enable loop closure in Visual SLAM
- Add wheel odometry fusion
- Decrease `map_update_interval` for more frequent corrections

### 5.5 map Jump

**Symptom**: Global costmap jumps when loop closure corrects

**Cause**: Normal REP-105 behavior — `map→odom` transform can jump

**Fix**: 
- This is expected behavior
- Nav2 handles this via `transform_tolerance`
- Increase `transform_tolerance` if jumps cause planning failures

## 6. Nav2 TF Timing

```
Time Budget for TF:
  VSLAM odom→base_link:      33ms  (30 Hz)
  VSLAM map→odom correction: 1000ms (1 Hz, on loop closure)
  Camera sensor data:         33ms  (30 Hz)
  Costmap update:             200ms (5 Hz)
  Planner compute:           1000ms (1 Hz)
  Controller compute:          50ms (20 Hz)

  Total end-to-end latency:   ~150ms (sensor → cmd_vel)
```

## 7. TF Debug Tools

```bash
# Tree visualization
ros2 run tf2_tools view_frames
evince frames.pdf &

# Monitor TF rate stats
ros2 topic hz /tf

# Check specific transform age
ros2 run tf2_ros tf2_monitor --transforms map base_link

# Echo with timing
ros2 run tf2_ros tf2_echo map base_link --ros-args -r __ns:=/robot_0
```
