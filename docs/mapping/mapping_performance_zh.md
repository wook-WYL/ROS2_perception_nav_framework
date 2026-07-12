---
status: current
last_verified: 2026-07-09
translated_from: docs/mapping/mapping_performance.md
translated_date: 2026-07-09
---

# 建图性能分析（中文版）

> Jetson Orin NX 上 Nvblox + VSLAM 的性能数据

---

## 硬件基线

- 平台：Jetson Orin NX（16GB）
- JetPack 6.0，CUDA 12.6
- Docker 镜像：`ros2_framework:dev`
- ROS_DOMAIN_ID：99

## 性能指标

| 指标 | 值 |
|------|---|
| VSLAM GPU | 25-40% |
| Nvblox GPU | 20-35% |
| GPU 内存总计 | ~4-5 GB |
| CPU | ~25%（3 核） |
| 深度整合速率 | 30 Hz |
| ESDF 更新速率 | 10 Hz |
| Mesh 发布速率 | 5 Hz |
| Map Slice 发布速率 | 5 Hz |

## 优化建议

- 降低 `voxel_size` 到 0.10m 可减少 70% GPU 内存
- 禁用 mesh（`update_mesh_rate_hz: 0`）节省 ~500 MB
- 减少 `integrate_depth_rate_hz` 到 15 Hz 降低 GPU 使用率
