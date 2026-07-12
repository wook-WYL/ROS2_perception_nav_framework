---
status: current
last_verified: 2026-07-09
translated_from: docs/slam/slam_debug.md
translated_date: 2026-07-09
---

# Visual SLAM 调试指南（中文版）

> Isaac ROS Visual SLAM 调试方法 — 含立体视觉诊断

---

## 1. 快速诊断

```bash
ros2 node info /visual_slam_node
ros2 topic hz /visual_slam/image_0
ros2 topic hz /visual_slam/image_1
ros2 topic hz /visual_slam/tracking/odometry
ros2 run tf2_ros tf2_echo map base_link
```

## 2. 常见调试场景

### 2.1 VSLAM 无法初始化

```bash
ros2 topic hz /camera/left_ir/image_raw
ros2 topic hz /camera/right_ir/image_raw
ros2 topic echo /camera/left_ir/image_raw --once | grep -E "width|height"
ros2 topic echo /camera/left_ir/camera_info --once | grep -E "fx|fy|width|height"
```

### 2.2 跟踪质量差

```bash
ros2 topic echo /visual_slam/tracking/odometry --once
ros2 topic hz /visual_slam/tracking/odometry
# 应为 ~30 Hz — 如果更低，GPU 可能过载
ros2 run tf2_ros tf2_monitor
```

### 2.3 立体同步问题

```bash
ros2 topic hz /camera/left_ir/image_raw &
ros2 topic hz /camera/right_ir/image_raw &
ros2 param get /camera/ob_camera_node enable_frame_sync
ros2 param get /visual_slam_node image_jitter_threshold_ms
```

### 2.4 TF 链中断

```bash
ros2 run tf2_tools view_frames
ros2 run tf2_ros tf2_echo map odom          # ~1 Hz
ros2 run tf2_ros tf2_echo odom base_link    # ~30 Hz
ros2 run tf2_ros tf2_echo base_link camera_link
ros2 topic hz /tf
```

## 3. 性能监控

```bash
nvidia-smi
top -p $(pgrep -f visual_slam_node)
ros2 topic bw /camera/left_ir/image_raw
```

## 4. 完整诊断脚本

```bash
#!/bin/bash
echo "=== VSLAM 诊断 ==="
echo -n "节点运行: "
ros2 node list 2>/dev/null | grep visual_slam_node || echo "未找到"
echo -n "IR 左目速率: "
ros2 topic hz /camera/left_ir/image_raw --window 5 2>/dev/null | tail -1
echo -n "IR 右目速率: "
ros2 topic hz /camera/right_ir/image_raw --window 5 2>/dev/null | tail -1
echo -n "里程计速率: "
ros2 topic hz /visual_slam/tracking/odometry --window 5 2>/dev/null | tail -1
echo -n "TF 链: "
timeout 3 ros2 run tf2_ros tf2_echo map base_link 2>/dev/null && echo "正常" || echo "中断"
echo "=== 完成 ==="
```
