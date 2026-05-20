# Costmap Bridge — Nvblox → Nav2 Integration

> 将 Nvblox 的 GPU 加速 Occupancy/ESDF 地图桥接到 Nav2 Costmap 的标准接口

---

## 1. Problem Statement

Nvblox 发布 OccupancyGrid 到 `/nvblox_node/map_slice`，但：
- QoS 为 VOLATILE（Nav2 需要 TRANSIENT_LOCAL）
- Topic 名称不匹配（Nav2 期望 `/map`）
- Frame 可能需要调整

Costmap Bridge 解决这些问题。

## 2. Bridge Components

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

| Parameter | Default | Description |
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
- 120° 水平 FOV
- 0.2m–5.0m 检测范围

**参数**：

| Parameter | Default | Description |
|---|---|---|
| `depth_topic` | `/camera/depth/image_raw` | 深度图输入 |
| `scan_topic` | `/scan` | 激光扫描输出 |
| `range_min` | `0.2` | 最小检测距离 |
| `range_max` | `5.0` | 最大检测距离 |
| `angle_min` | `-1.0472` | 最小角度 (-60°) |
| `angle_max` | `1.0472` | 最大角度 (+60°) |

## 3. Data Flow

```mermaid
graph TD
    NVBLOX[Nvblox Node] -->|occupancy_grid| MS[/nvblox_node/map_slice]
    MS --> MB[map_bridge]
    MB -->|TRANSIENT_LOCAL| MAP[/map]
    MAP --> GCS[Global Costmap Static Layer]

    CAMERA[Depth Camera] -->|depth_image| DI[/camera/depth/image_raw]
    DI --> D2S[depth_to_scan]
    D2S -->|LaserScan| SCAN[/scan]
    SCAN --> LCS[Local Costmap Obstacle Layer]

    CAMERA -->|pointcloud| PC[/camera/depth/points]
    PC --> VL[Voxel Layer]
    VL --> LCS2[Local Costmap Voxel Layer]
```

## 4. Launch Commands

```bash
# Basic bridge only (Nvblox → /map)
ros2 launch navigation costmap_bridge.launch.py

# With depth→scan for LiDAR-free robots
ros2 launch navigation costmap_bridge.launch.py enable_depth_scan:=true

# Custom topics
ros2 launch navigation costmap_bridge.launch.py \
  nvblox_map_topic:=/nvblox_node/static_occupancy_grid \
  output_map_topic:=/map
```

## 5. Verification

```bash
# 1. Check Nvblox is publishing
ros2 topic hz /nvblox_node/map_slice
# Expected: ~5 Hz

# 2. Check bridge is republishing to /map
ros2 topic hz /map
# Expected: ~5 Hz

# 3. Check QoS
ros2 topic info /map --verbose
# Expected: Durability: TRANSIENT_LOCAL

# 4. Compare frame_id
ros2 topic echo /map --once | grep frame_id
# Expected: frame_id: map

# 5. Check OccupancyGrid metadata
ros2 topic echo /map --once | grep -A5 info
# Expected: resolution: 0.05, width/height non-zero
```

## 6. When to Use depth_to_scan

| Scenario | Use depth_to_scan? |
|---|---|
| No LiDAR, only depth camera | Yes (primary obstacle source) |
| Depth pointcloud too dense | Yes (lightweight alternative) |
| Pointcloud in voxel layer works | No (pointcloud is more accurate) |
| Using Nvblox ESDF for local | No (ESDF already provides obstacle info) |

## 7. ESDF → Local Costmap (Future)

当前方案使用 PointCloud → Voxel Layer 处理局部障碍物。未来可直接使用 Nvblox ESDF：

```yaml
# Future: ESDF-based local costmap
local_costmap:
  plugins: ["esdf_layer", "inflation_layer"]
  esdf_layer:
    plugin: "esdf_costmap_plugin::ESDFLayer"
    topic: "/nvblox_node/combined_esdf_slice"
```

优势：
- GPU 加速（Nvblox 直接计算距离场）
- 更准确的障碍物距离（ESDF 给出精确距离，而非二值占据）
- 更少的数据传输（ESDF slice 比 PointCloud 小）

## 8. Performance

| Component | CPU | Memory | Note |
|---|---|---|---|
| `map_bridge` | < 1% | < 10 MB | 简单 relay |
| `depth_to_scan` | ~3% | < 20 MB | NumPy 处理 640×400 |
| Combined | < 5% | < 30 MB | 对 Orin NX 几乎无影响 |
