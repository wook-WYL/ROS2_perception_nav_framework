# 导航调试指南

> Nav2 导航栈的调试方法与常见问题解决

---

## 1. 调试检查清单

按顺序检查，每一步必须在确认正常后再进行下一步：

```
[ ] 1. TF 树：         map → odom → base_link 可用
[ ] 2. /map topic：    OccupancyGrid 以 TRANSIENT_LOCAL QoS 发布
[ ] 3. 全局代价地图：   /global_costmap/costmap_raw 显示正确地图
[ ] 4. 局部代价地图：   /local_costmap/costmap_raw 显示障碍物
[ ] 5. 规划器：         设置目标后 /plan 正常发布
[ ] 6. 控制器：         跟随路径时 /cmd_vel 非零
[ ] 7. 机器人：         实际移动
```

## 2. 逐步调试命令

### 步骤 1：TF 树

```bash
# 验证三个坐标变换
ros2 run tf2_ros tf2_echo map base_link --timeout 2
# 必须成功

# 检查频率
ros2 topic hz /tf
# 必须 >= 20 Hz
```

### 步骤 2：Map Topic

```bash
# 检查 Nvblox 输出
ros2 topic hz /nvblox_node/map_slice
# 期望: ~5 Hz

# 检查桥接输出
ros2 topic hz /map
# 期望: ~5 Hz

# 检查 QoS（必须为 TRANSIENT_LOCAL）
ros2 topic info /map --verbose | grep -i durability

# 检查 OccupancyGrid 内容
ros2 topic echo /map --once | head -20
```

### 步骤 3：全局代价地图

```bash
# 检查全局代价地图发布
ros2 topic hz /global_costmap/costmap_raw
# 期望: ~0.5 Hz

# 在 RViz 中查看
# Add → By Topic → /global_costmap/costmap_raw → Map

# 检查 static_layer 错误
ros2 run rqt_console rqt_console &
# 过滤: costmap
```

### 步骤 4：局部代价地图

```bash
# 检查点云数据源
ros2 topic hz /camera/depth/points
# 期望: ~30 Hz

# 检查局部代价地图
ros2 topic hz /local_costmap/costmap_raw
# 期望: ~2 Hz

# 检查是否标记了障碍物
ros2 topic echo /local_costmap/costmap_raw --once | grep -c "100"
# 非零计数 = 检测到障碍物
```

### 步骤 5：规划器

```bash
# 发送导航目标后检查
ros2 topic echo /plan --once

# 路径应包含多个位姿点
ros2 topic echo /plan | grep "pose:" | wc -l
# 应该 > 5 个位姿点（找到路径时）

# 检查规划器服务器日志
# 查找: "Planning took X ms"
```

### 步骤 6：控制器

```bash
# 检查 cmd_vel 输出
ros2 topic hz /cmd_vel
# 期望: ~20 Hz（导航时）

# 检查 cmd_vel 数值
ros2 topic echo /cmd_vel
# linear.x 应该非零（机器人应移动时）
# angular.z 应调整航向

# 检查控制器服务器日志
```

### 步骤 7：机器人运动

```bash
# 监控 cmd_vel 到达机器人控制器
ros2 topic echo /cmd_vel

# 检查机器人控制器是否处理
ros2 node info /robot_controller
```

## 3. RQt 调试面板

```bash
# 完整调试布局
ros2 run rqt_runtime_monitor rqt_runtime_monitor &

# 节点图
ros2 run rqt_graph rqt_graph &

# Topic 监控
ros2 run rqt_topic rqt_topic &
```

## 4. 常见错误

### 错误："No map received"

```
[global_costmap]: No map received
```

**解决方案**：
```bash
# 检查 Nvblox 是否发布
ros2 topic info /nvblox_node/map_slice

# 检查桥接是否运行
ros2 node list | grep map_bridge

# 检查 /map QoS
ros2 topic info /map --verbose | grep Durability
# 必须是: TRANSIENT_LOCAL
```

### 错误："Lookup would require extrapolation"

```
[controller_server]: Transform from odom to base_link was not available
Lookup would require extrapolation into the past
```

**解决方案**：
```bash
# 在 nav2_params.yaml 中增大坐标变换容差
controller_server:
  ros__parameters:
    transform_tolerance: 0.5  # 从默认 0.1 增大

# 检查 TF 时间戳是否同步
ros2 topic echo /tf | grep stamp | head -5
```

### 错误："Goal was unable to be reached"

```
[bt_navigator]: Goal was unable to be reached
```

**可能原因**：
1. 路径被障碍物阻塞 → 检查 `/local_costmap/costmap_raw`
2. 目标点在障碍物内 → 将目标移到空闲空间
3. 未找到路径 → 减小 `allow_unknown` 或增大 `max_planning_time`
4. 控制器超时 → 增大 `movement_time_allowance`

### 错误："Costmap2DROS transform timeout"

```
[local_costmap]: Costmap2DROS transform timeout.
Could not get robot pose, cancelling planning.
```

**解决方案**：
```bash
# TF 频率太低 — 检查 VSLAM 发布频率
ros2 topic hz /tf

# 或增大代价地图的坐标变换容差
local_costmap:
  local_costmap:
    ros__parameters:
      transform_tolerance: 0.5  # 增大
```

## 5. 性能调试

### CPU 分析

```bash
# 检查每个 Nav2 节点的 CPU 使用率
htop -p $(pgrep -f "controller_server|planner_server|bt_navigator")

# ROS2 CPU 监控
ros2 topic hz /global_costmap/costmap_raw
ros2 topic hz /local_costmap/costmap_raw
ros2 topic hz /cmd_vel
```

### 内存分析

```bash
# 每个节点的内存使用
ps aux | grep -E "controller_server|planner_server|costmap"

# 总内存
free -h
```

### GPU 分析（Jetson Orin）

```bash
# 监控 GPU 使用率
tegrastats

# 检查 Nvblox GPU 使用
# (在 Docker 容器内运行)
```

## 6. 日志级别

为特定节点启用详细日志：

```bash
# 启动时使用调试日志
ros2 launch navigation nav2_bringup.launch.py \
  log_level:=debug

# 或运行时修改
ros2 param set /controller_server log_level DEBUG
ros2 param set /planner_server log_level DEBUG
```

## 7. 录制调试数据

```bash
# 录制导航相关 topic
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
