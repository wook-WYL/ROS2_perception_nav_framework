---
status: current
last_verified: 2026-07-09
translated_from: docs/mapping/mapping_pipeline.md
translated_date: 2026-07-09
---

# 建图管线 — Gemini 335L → VSLAM → Nvblox（中文版）

> GPU 加速 3D 建图管线：从深度相机到 TSDF/ESDF 占据地图

---

## 1. 架构

```
HOST (Jetson Orin NX)
┌──────────────────┐
│ Gemini 335L      │
│ ├─ 左 IR ──────────┐
│ ├─ 右 IR ──────────┤
│ ├─ 深度 ───────────┼────┐
│ └─ TF (camera)     │    │
└────────────────────┘    │
            DDS/ROS2 (domain 99)
                   ▼    ▼
DOCKER (ros2_framework:dev)
┌─────────────────────────┐    ┌──────────────────────────────┐
│ Isaac ROS Visual SLAM   │    │ Nvblox（GPU TSDF/ESDF）      │
│ 输入：立体 IR 图像       │    │ 输入：深度图 + TF            │
│ 输出：/tf + /odom       │───→│ 输出：/nvblox_node/map_slice │
└─────────────────────────┘    └──────────────────────────────┘
```

## 2. 管线阶段

1. **相机采集（宿主机）**：Gemini 335L 输出立体 IR + 深度
2. **视觉里程计（Docker, GPU）**：cuVSLAM 12.6 估算 6-DOF 位姿
3. **TSDF 集成（Docker, GPU）**：Nvblox 将深度投影到 3D，重建 TSDF（5cm 分辨率）
4. **输出发布（Docker）**：`/nvblox_node/map_slice` → Nav2

## 3. 启动方式

### 方式 1：完整感知管线（推荐）

```bash
ros2 launch perception perception_bringup.launch.py
```

### 方式 2：完整系统

```bash
ros2 launch system system_bringup.launch.py
```

### 方式 3：Nvblox 单独启动（需 VSLAM 已运行）

```bash
ros2 launch nvblox_mapping nvblox_bringup.launch.py
```

## 4. 参数调优

| voxel_size | 内存（100m³） | 细节 | GPU 负载 |
|------------|-------------|------|---------|
| 0.02m | ~1.2 GB | 高 | 高 |
| **0.05m** | ~80 MB | 中 | 中 |
| 0.10m | ~10 MB | 低 | 低 |

默认：**0.05m**

## 5. 性能（Orin NX）

- GPU 内存：~2-3 GB（5cm voxel）
- CPU：VSLAM 1-2 核 + Nvblox 1 核
- 深度带宽：~12 MB/s
- DDS 总带宽：~15-20 MB/s
- ROS_DOMAIN_ID：**99**

## 6. 验证检查清单

- [ ] `ros2 topic hz /camera/left_ir/image_raw` → ~30 Hz
- [ ] `ros2 topic hz /camera/depth/image_raw` → ~30 Hz
- [ ] `ros2 run tf2_ros tf2_echo map base_link` → 更新中
- [ ] `ros2 topic hz /nvblox_node/map_slice` → ~5 Hz
- [ ] `ros2 topic info /nvblox_node/map_slice` → frame_id: map
- [ ] 无 CUDA 或 TF 查询错误
