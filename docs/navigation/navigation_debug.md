# Navigation Debugging Guide

> Nav2 导航栈的调试方法与常见问题解决

---

## 1. Debug Checklist

按顺序检查，每个步骤必须在下一步之前确认正常：

```
[ ] 1. TF Tree: map → odom → base_link available
[ ] 2. /map topic: OccupancyGrid publishing with TRANSIENT_LOCAL QoS
[ ] 3. Global Costmap: /global_costmap/costmap_raw shows correct map
[ ] 4. Local Costmap: /local_costmap/costmap_raw shows obstacles
[ ] 5. Planner: /plan published when goal set
[ ] 6. Controller: /cmd_vel non-zero when following path
[ ] 7. Robot: actually moves
```

## 2. Step-by-Step Debug Commands

### Step 1: TF Tree

```bash
# Verify all three transforms
ros2 run tf2_ros tf2_echo map base_link --timeout 2
# Must succeed

# Check rate
ros2 topic hz /tf
# Must be >= 20 Hz
```

### Step 2: Map Topic

```bash
# Check Nvblox output
ros2 topic hz /nvblox_node/map_slice
# Expected: ~5 Hz

# Check bridge output
ros2 topic hz /map
# Expected: ~5 Hz

# Check QoS (must be TRANSIENT_LOCAL)
ros2 topic info /map --verbose | grep -i durability

# Check OccupancyGrid content
ros2 topic echo /map --once | head -20
```

### Step 3: Global Costmap

```bash
# Check global costmap publications
ros2 topic hz /global_costmap/costmap_raw
# Expected: ~0.5 Hz

# View content in RViz
# Add → By Topic → /global_costmap/costmap_raw → Map

# Check for static_layer errors
ros2 run rqt_console rqt_console &
# Filter: costmap
```

### Step 4: Local Costmap

```bash
# Check pointcloud source
ros2 topic hz /camera/depth/points
# Expected: ~30 Hz

# Check local costmap
ros2 topic hz /local_costmap/costmap_raw
# Expected: ~2 Hz

# Check if obstacles are marked
ros2 topic echo /local_costmap/costmap_raw --once | grep -c "100"
# Non-zero count = obstacles detected
```

### Step 5: Planner

```bash
# Send a navigation goal and check
ros2 topic echo /plan --once

# Path should contain multiple poses
ros2 topic echo /plan | grep "pose:" | wc -l
# Should be > 5 poses if path found

# Check planner server logs
# Look for: "Planning took X ms"
```

### Step 6: Controller

```bash
# Check cmd_vel output
ros2 topic hz /cmd_vel
# Expected: ~20 Hz when navigating

# Check cmd_vel values
ros2 topic echo /cmd_vel
# linear.x should be non-zero when robot should move
# angular.z should adjust heading

# Check controller server logs
```

### Step 7: Robot Movement

```bash
# Monitor cmd_vel reaching robot controller
ros2 topic echo /cmd_vel

# Check if robot controller processes it
ros2 node info /robot_controller
```

## 3. RQt Debug Dashboard

```bash
# Full debug layout
ros2 run rqt_runtime_monitor rqt_runtime_monitor &

# Node graph
ros2 run rqt_graph rqt_graph &

# Topic monitor
ros2 run rqt_topic rqt_topic &
```

## 4. Common Errors

### Error: "No map received"

```
[global_costmap]: No map received
```

**Solution**:
```bash
# Check if Nvblox is publishing
ros2 topic info /nvblox_node/map_slice

# Check if bridge is running
ros2 node list | grep map_bridge

# Check /map QoS
ros2 topic info /map --verbose | grep Durability
# Must be: TRANSIENT_LOCAL
```

### Error: "Lookup would require extrapolation"

```
[controller_server]: Transform from odom to base_link was not available
Lookup would require extrapolation into the past
```

**Solution**:
```bash
# Increase transform tolerance in nav2_params.yaml
controller_server:
  ros__parameters:
    transform_tolerance: 0.5  # Increase from default 0.1

# Check TF timestamps are synchronized
ros2 topic echo /tf | grep stamp | head -5
```

### Error: "Goal was unable to be reached"

```
[bt_navigator]: Goal was unable to be reached
```

**Possible causes**:
1. Path blocked by obstacles → Check `/local_costmap/costmap_raw`
2. Goal inside obstacle → Move goal to free space
3. No path found → Reduce `allow_unknown` or increase `max_planning_time`
4. Controller timeout → Increase `movement_time_allowance`

### Error: "Costmap2DROS transform timeout"

```
[local_costmap]: Costmap2DROS transform timeout.
Could not get robot pose, cancelling planning.
```

**Solution**:
```bash
# TF rate too low — check VSLAM publishing rate
ros2 topic hz /tf

# Or increase costmap transform_tolerance
local_costmap:
  local_costmap:
    ros__parameters:
      transform_tolerance: 0.5  # Increase
```

## 5. Performance Debug

### CPU Profiling

```bash
# Check per-node CPU usage
htop -p $(pgrep -f "controller_server|planner_server|bt_navigator")

# ROS2 CPU monitor
ros2 topic hz /global_costmap/costmap_raw
ros2 topic hz /local_costmap/costmap_raw
ros2 topic hz /cmd_vel
```

### Memory Profiling

```bash
# Per-node memory
ps aux | grep -E "controller_server|planner_server|costmap"

# Total memory
free -h
```

### GPU Profiling (Jetson Orin)

```bash
# Monitor GPU usage
tegrastats

# Check Nvblox GPU usage
# (runs inside Docker container)
```

## 6. Logging Levels

Enable verbose logging for specific nodes:

```bash
# Launch with debug logging
ros2 launch navigation nav2_bringup.launch.py \
  log_level:=debug

# Or change at runtime
ros2 param set /controller_server log_level DEBUG
ros2 param set /planner_server log_level DEBUG
```

## 7. Recording Debug Data

```bash
# Record navigation-relevant topics
ros2 bag record \
  /tf /tf_static \
  /map \
  /global_costmap/costmap_raw \
  /local_costmap/costmap_raw \
  /plan /local_plan \
  /cmd_vel \
  /odom \
  -o data/bags/nav_debug
```
