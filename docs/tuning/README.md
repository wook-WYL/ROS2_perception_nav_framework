---
status: current
last_verified: 2026-07-11
---

# 参数调优指南

> 系统各模块的参数说明与调优建议

---

## 调优优先级

```
1. 机器人参数      → 必须首先正确配置（尺寸、传感器位姿）
2. 相机参数        → 影响图像质量和 VSLAM 初始化
3. VSLAM 参数      → 影响跟踪稳定性和 TF 质量
4. Nvblox 参数     → 影响地图质量和 GPU 内存
5. Nav2 导航参数   → 影响路径规划和控制性能
```

---

## 文档索引

| 模块 | 文档 | 配置文件 |
|------|------|---------|
| 机器人 | [robot_tuning.md](robot_tuning.md) | `config/robot/robot_params.yaml` |
| 相机 | [camera_tuning.md](camera_tuning.md) | `config/camera/gemini335l_params.yaml` |
| VSLAM | [vslam_tuning.md](vslam_tuning.md) | `src/perception/visual_slam/config/visual_slam_params.yaml` |
| Nvblox | [nvblox_tuning.md](nvblox_tuning.md) | `src/perception/nvblox/config/nvblox_base.yaml` |
| Nav2 | [nav2_tuning.md](nav2_tuning.md) | `config/nav2/nav2_params.yaml` |

---

## 快速调优工作流

```bash
# 1. 修改参数
vim src/perception/visual_slam/config/visual_slam_params.yaml

# 2. 编译
make build

# 3. 重启对应模块
ros2 launch /workspaces/ros2_framework/launch/perception/perception_bringup.launch.py

# 4. 验证效果
ros2 topic hz /visual_slam/tracking/odometry
```
