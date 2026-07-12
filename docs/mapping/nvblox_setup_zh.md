---
status: current
last_verified: 2026-07-09
translated_from: docs/mapping/nvblox_setup.md
translated_date: 2026-07-09
---

# Nvblox 搭建指南（中文版）

> Nvblox GPU 加速 3D 建图 — 搭建与配置

---

## 1. 概述

Nvblox 从深度相机和 VSLAM 位姿重建 3D 场景，输出 TSDF、ESDF 和 OccupancyGrid。

## 2. 前提条件

```bash
# 相机驱动（宿主机）
ros2 topic hz /camera/depth/image_raw      # → ~30 Hz
# Visual SLAM（Docker）
ros2 run tf2_ros tf2_echo map base_link     # → 更新中
```

## 3. 启动

```bash
# 单独 Nvblox
ros2 launch nvblox_mapping nvblox_bringup.launch.py
# 感知管线
ros2 launch perception perception_bringup.launch.py
# 全系统
ros2 launch system system_bringup.launch.py
# 禁用 ESDF 以节省 GPU 内存
ros2 launch nvblox_mapping nvblox_bringup.launch.py enable_esdf:=false
```

## 4. 配置文件

| 文件 | 用途 |
|------|------|
| `src/perception/nvblox/config/nvblox_base.yaml` | 基础参数 |
| `src/perception/nvblox/config/nvblox_gemini335l.yaml` | Gemini 335L 专属覆盖 |
| `config/nvblox/tsdf.yaml` | TSDF 独立参数 |
| `config/nvblox/esdf.yaml` | ESDF 独立参数 |

## 5. 关键参数

- `voxel_size: 0.05` — 5cm 分辨率
- `integrate_depth_rate_hz: 30` — 满帧率
- `update_esdf_rate_hz: 10` — 实时 Nav2
- `esdf_mode: "2d"`, `esdf_slice_height: 0.0` — 地面高度

## 6. 验证

```bash
ros2 topic hz /nvblox_node/map_slice              # → ~5 Hz
ros2 topic hz /nvblox_node/mesh                   # → ~5 Hz
ros2 topic echo /nvblox_node/map_slice --once | grep frame_id
# 期望: frame_id: map
```
