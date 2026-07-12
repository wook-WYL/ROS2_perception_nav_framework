---
status: current
last_verified: 2026-07-09
translated_from: docs/slam/slam_topics.md
translated_date: 2026-07-09
---

# SLAM Topic 参考（中文版）

> Visual SLAM 相关的所有 Topic 列表

---

## 输入 Topic（VSLAM 订阅）

| Topic | 类型 | 速率 | 来源 |
|-------|------|------|------|
| `/camera/left_ir/image_raw` | `sensor_msgs/Image` | 30 Hz | orbbec_camera（宿主机） |
| `/camera/left_ir/camera_info` | `sensor_msgs/CameraInfo` | latch | orbbec_camera（宿主机） |
| `/camera/right_ir/image_raw` | `sensor_msgs/Image` | 30 Hz | orbbec_camera（宿主机） |
| `/camera/right_ir/camera_info` | `sensor_msgs/CameraInfo` | latch | orbbec_camera（宿主机） |
| `/camera/accel/sample` | `sensor_msgs/Imu` | 200 Hz | orbbec_camera（宿主机，可选） |

## 输出 Topic（VSLAM 发布）

| Topic | 类型 | 速率 | 消费者 |
|-------|------|------|--------|
| `/visual_slam/tracking/odometry` | `nav_msgs/Odometry` | ~30 Hz | Nav2、Nvblox、TF |
| `/visual_slam/tracking/vo_pose` | `geometry_msgs/PoseStamped` | ~30 Hz | RViz、录制 |
| `/tf` | `tf2_msgs/TFMessage` | ~30 Hz | 全部模块 |
| `/tf_static` | `tf2_msgs/TFMessage` | latch | 全部模块 |

## TF 变换

| 变换 | 速率 | 说明 |
|------|------|------|
| `map` → `odom` | ~1 Hz | 回环检测修正（可跳变） |
| `odom` → `base_link` | ~30 Hz | VIO 位姿（平滑连续） |

## 验证命令

```bash
ros2 topic list | grep visual_slam
ros2 topic hz /camera/left_ir/image_raw
ros2 topic hz /visual_slam/tracking/odometry
```
