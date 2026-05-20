# Costmap Bridge — Nvblox → Nav2 桥接层

> 将 Nvblox 的 GPU 加速 Occupancy/ESDF 地图桥接到 Nav2 Costmap 标准接口

---

## 1. 问题描述

Nvblox 将 OccupancyGrid 发布到 `/nvblox_node/map_slice`，但存在以下问题：
- QoS 为 VOLATILE（Nav2 需要 TRANSIENT_LOCAL）
- Topic 名称不匹配（Nav2 期望 `/map`）
- Frame 可能需要调整

Costmap Bridge 解决这些问题。

## 2. 桥接组件

### 2.1 Map Bridge (`map_bridge`)

```
/nvblox_node/map_slice ──→ [map_bridge] ──→ /map
  (VOLATILE, RELIABLE)                      (TRANSIENT_LOCAL, RELIABLE)
```

**功能**：
- QoS 转换：VOLATILE → TRANSIENT_LOCAL（支持 late joiner）
- Frame ID 修正：确保 frame_id 为 `map`
- 频率控制：可配置发布频率（默认 5 Hz）

**参数**：

| 参数 | 默认值 | 说明 |
|---|---|---|
| `input_topic` | `/nvblox_node/map_slice` | Nvblox 输入主题 |
| `output_topic` | `/map` | Nav2 输出主题 |
| `global_frame` | `map` | 全局坐标系 |
| `publish_rate` | `5.0` | 发布频率 (Hz) |

### 2.2 Depth to Scan (`depth_to_scan`)

```
/camera/depth/image_raw ──→ [depth_to_scan] ──→ /scan
```

**功能**（可选，用于无LiDAR机器人）：
- 深度图中间行提取 → 激光扫描
- 120° 水平视场角
- 0.2m–5.0m 检测范围

**参数**：

| 参数 | 默认值 | 说明 |
|---|---|---|
| `depth_topic` | `/camera/depth/image_raw` | 深度图输入 |
| `scan_topic` | `/scan` | 激光扫描输出 |
| `range_min` | `0.2` | 最小检测距离 |
| `range_max` | `5.0` | 最大检测距离 |
| `angle_min` | `-1.0472` | 最小角度 (-60°) |
| `angle_max` | `1.0472` | 最大角度 (+60°) |

## 3. 数据流

```mermaid
graph TD
    NVBLOX[Nvblox Node] -->|occupancy_grid| MS[/nvblox_node/map_slice]
    MS --> MB[map_bridge]
    MB -->|TRANSIENT_LOCAL| MAP[/map]
    MAP --> GCS[全局代价地图 Static Layer]

    CAMERA[深度相机] -->|depth_image| DI[/camera/depth/image_raw]
    DI --> D2S[depth_to_scan]
    D2S -->|LaserScan| SCAN[/scan]
    SCAN --> LCS[局部代价地图 Obstacle Layer]

    CAMERA -->|pointcloud| PC[/camera/depth/points]
    PC --> VL[Voxel Layer]
    VL --> LCS2[局部代价地图 Voxel Layer]
```

## 4. 启动命令

```bash
# 仅桥接（Nvblox → /map）
ros2 launch navigation costmap_bridge.launch.py

# 含深度图→激光扫描（无LiDAR机器人）
ros2 launch navigation costmap_bridge.launch.py enable_depth_scan:=true

# 自定义 topic
ros2 launch navigation costmap_bridge.launch.py \
  nvblox_map_topic:=/nvblox_node/static_occupancy_grid \
  output_map_topic:=/map
```

## 5. 验证

```bash
# 1. 检查 Nvblox 是否发布
ros2 topic hz /nvblox_node/map_slice
# 期望: ~5 Hz

# 2. 检查桥接是否转发到 /map
ros2 topic hz /map
# 期望: ~5 Hz

# 3. 检查 QoS
ros2 topic info /map --verbose
# 期望: Durability: TRANSIENT_LOCAL

# 4. 对比 frame_id
ros2 topic echo /map --once | grep frame_id
# 期望: frame_id: map

# 5. 检查 OccupancyGrid 元数据
ros2 topic echo /map --once | grep -A5 info
# 期望: resolution: 0.05, width/height 非零
```

## 6. 何时使用 depth_to_scan

| 场景 | 是否使用 depth_to_scan？ |
|---|---|
| 无 LiDAR，仅有深度相机 | 是（主要障碍物感知源） |
| 深度点云太密集 | 是（轻量替代方案） |
| 点云在 voxel layer 中正常工作 | 否（点云更精确） |
| 使用 Nvblox ESDF 做局部避障 | 否（ESDF 已提供障碍物信息） |

## 7. ESDF → 局部代价地图（未来方案）

当前方案使用 PointCloud → Voxel Layer 处理局部障碍物。未来可直接使用 Nvblox ESDF：

```yaml
# 未来: 基于 ESDF 的局部代价地图
local_costmap:
  plugins: ["esdf_layer", "inflation_layer"]
  esdf_layer:
    plugin: "esdf_costmap_plugin::ESDFLayer"
    topic: "/nvblox_node/combined_esdf_slice"
```

优势：
- GPU 加速（Nvblox 直接计算距离场）
- 更准确的障碍物距离（ESDF 给出精确距离，而非二值占据）
- 更少的数据传输（ESDF slice 比 PointCloud 小得多）

## 8. 性能

| 组件 | CPU | 内存 | 备注 |
|---|---|---|---|
| `map_bridge` | < 1% | < 10 MB | 简单转发 |
| `depth_to_scan` | ~3% | < 20 MB | NumPy 处理 640×400 |
| 合计 | < 5% | < 30 MB | 对 Orin NX 几乎无影响 |
