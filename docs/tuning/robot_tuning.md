---
status: current
last_verified: 2026-07-11
---

# 机器人参数调优

> 配置文件：`config/robot/robot_params.yaml`

---

## 参数表

### 机器人本体

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `robot.id` | `robot_0` | 机器人标识符，多机器人时需唯一 |
| `robot.type` | `differential` | 驱动类型：`differential` / `ackermann` / `omni` |
| `robot.dimensions.length` | `0.6` | 长度 (m) |
| `robot.dimensions.width` | `0.45` | 宽度 (m) |
| `robot.dimensions.height` | `0.55` | 高度 (m) |
| `robot.wheel_radius` | `0.075` | 轮子半径 (m) |
| `robot.wheel_separation` | `0.35` | 轮距 (m) |
| `robot.max_linear_velocity` | `0.5` | 最大线速度 (m/s) |
| `robot.max_angular_velocity` | `1.0` | 最大角速度 (rad/s) |
| `robot.max_linear_acceleration` | `0.5` | 最大线加速度 (m/s²) |
| `robot.max_angular_acceleration` | `1.0` | 最大角加速度 (rad/s²) |

### 坐标系 (REP-105)

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `frames.map` | `map` | 世界固定坐标系 |
| `frames.odom` | `odom` | 里程计漂移坐标系 |
| `frames.base_link` | `base_link` | 机器人本体坐标系 |
| `frames.base_footprint` | `base_footprint` | 地面投影坐标系 |

### 传感器安装位姿

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `sensors[0].id` | `gemini335l_front` | 传感器名称 |
| `sensors[0].type` | `rgbd_stereo` | 传感器类型 |
| `sensors[0].pose.x` | `0.15` | 前向偏移 (m) |
| `sensors[0].pose.y` | `0.0` | 侧向偏移 (m) |
| `sensors[0].pose.z` | `0.35` | 高度 (m) |
| `sensors[0].pose.roll` | `0.0` | 横滚角 (rad) |
| `sensors[0].pose.pitch` | `0.0` | 俯仰角 (rad) |
| `sensors[0].pose.yaw` | `0.0` | 偏航角 (rad) |

---

## 调优要点

### 1. 机器人尺寸

影响 Nav2 的 `footprint` 和 `robot_radius`。必须与实际机器人一致：

```yaml
# 如果使用矩形 footprint
footprint: "[[0.3, 0.225], [0.3, -0.225], [-0.3, -0.225], [-0.3, 0.225]]"
# 0.6m 长 × 0.45m 宽

# 如果使用圆形
robot_radius: 0.25   # 半径 = max(长,宽)/2 + 安全余量
```

### 2. 速度限制

MPPI controller 的 `vx_max`、`wz_max` 必须与机器人实际能力匹配：

```yaml
controller_server:
  ros__parameters:
    FollowPath:
      vx_max: 0.5     # 必须 ≤ robot.max_linear_velocity
      wz_max: 1.0     # 必须 ≤ robot.max_angular_velocity
```

### 3. 相机安装位姿

`base_link → camera_link` 的 TF 必须与传感器安装位姿一致。修改位姿时需同步更新：

- `config/robot/robot_params.yaml` — 记录
- `launch/drivers/sensors_bringup.launch.py` — 实际发布 TF 的位置
