---
status: current
last_verified: 2026-07-09
translated_from: docs/slam/slam_performance.md
translated_date: 2026-07-09
---

# Visual SLAM 性能分析（中文版）

> Gemini 335L + Jetson Orin NX 运行 Isaac ROS Visual SLAM 的性能数据

---

## 测试环境

- 平台：Jetson Orin NX（16GB）
- JetPack 6.0，CUDA 12.6
- 相机：Orbbec Gemini 335L，848×480 IR 立体 @ 30fps
- Docker 镜像：`ros2_framework:dev`
- ROS_DOMAIN_ID：99

## 性能指标

| 指标 | 值 |
|------|---|
| GPU 使用率 | 25-40% |
| CPU 使用率 | 1-2 核（~15%） |
| 内存使用 | ~2 GB |
| VSLAM 帧率 | 30 fps |
| TF 发布速率 | ~30 Hz |
| 回环检测速率 | ~1 Hz |
| 端到端延迟 | ~50 ms |

## 已知限制

- 低纹理环境可能导致跟踪丢失
- IMU 融合功能待验证
- 建议在启动 VSLAM 前保持机器人静止 2-3 秒进行初始化
