# 建图话题完整参考 — 中文

## 话题映射图

```
相机 (宿主机)                   VSLAM (Docker)              Nvblox (Docker)
─────────────                   ──────────────              ────────────────
/camera/left_ir/image_raw ────→ visual_slam/image_0
/camera/left_ir/camera_info ──→ visual_slam/camera_info_0
/camera/right_ir/image_raw ───→ visual_slam/image_1
/camera/right_ir/camera_info ─→ visual_slam/camera_info_1
/camera/depth/image_raw ────────────────────────────────→ camera_0/depth/image
/camera/depth/camera_info ───────────────────────────────→ camera_0/depth/camera_info
                                  /tf ──────────────────→ /tf (订阅)
                                  /visual_slam/tracking/odometry
                                  /visual_slam/tracking/vo_path
                                                                /nvblox_node/tsdf_layer
                                                                /nvblox_node/static_esdf_pointcloud
                                                                /nvblox_node/static_occupancy_grid
```

## Nvblox 输入话题

### 深度图像
| 属性 | 值 |
|------|-----|
| 话题名 | `/camera/depth/image_raw` |
| 类型 | `sensor_msgs/msg/Image` |
| 编码 | `16UC1`（16位无符号，毫米） |
| 分辨率 | 848 × 480 |
| 频率 | 30 Hz |
| frame_id | `camera_color_optical_frame` |
| QoS | SENSOR_DATA |

Nvblox 重映射：`camera_0/depth/image` → `/camera/depth/image_raw`

### 深度相机信息
| 属性 | 值 |
|------|-----|
| 话题名 | `/camera/depth/camera_info` |
| 类型 | `sensor_msgs/msg/CameraInfo` |
| frame_id | `camera_color_optical_frame` |

Nvblox 重映射：`camera_0/depth/camera_info` → `/camera/depth/camera_info`

### TF（位姿来源）
| 属性 | 值 |
|------|-----|
| 话题名 | `/tf` |
| 类型 | `tf2_msgs/msg/TFMessage` |
| 必需链 | `map` → `odom` → `base_link` → `camera_link` |
| 发布者 | VSLAM + 相机驱动 |
| 频率 | 30 Hz |

### 静态 TF
| 属性 | 值 |
|------|-----|
| 话题名 | `/tf_static` |
| 必需变换 | `base_link` → `camera_link` |
| 偏移量 | x=0.15, y=0.0, z=0.35 |

## Nvblox 输出话题

### TSDF 体素层
| 属性 | 值 |
|------|-----|
| 话题名 | `/nvblox_node/tsdf_layer` |
| 类型 | `nvblox_msgs/msg/VoxelBlockLayer` |
| 内容 | TSDF 体素块（5cm 分辨率） |
| RViz 插件 | `nvblox_rviz_plugin/NvbloxVoxelBlockLayer` |

### ESDF 切片点云
| 属性 | 值 |
|------|-----|
| 话题名 | `/nvblox_node/static_esdf_pointcloud` |
| 类型 | `sensor_msgs/msg/PointCloud2` |
| 内容 | 2D ESDF 切片（彩虹色点云） |
| frame_id | `map` |
| 频率 | 10 Hz |

### 距离图切片（Nav2 输入）
| 属性 | 值 |
|------|-----|
| 话题名 | `/nvblox_node/static_map_slice` |
| 类型 | `nvblox_msgs/msg/DistanceMapSlice` |
| 内容 | 2D ESDF 距离值 |
| 用途 | 可转换为 Nav2 代价地图 |

### 占用栅格地图
| 属性 | 值 |
|------|-----|
| 话题名 | `/nvblox_node/static_occupancy_grid` |
| 类型 | `nav_msgs/msg/OccupancyGrid` |
| 内容 | 二值占用 (0-100) |
| 用途 | 直接作为 Nav2 代价地图输入 |

### 合并占用栅格
| 属性 | 值 |
|------|-----|
| 话题名 | `/nvblox_node/combined_occupancy_grid` |
| 类型 | `nav_msgs/msg/OccupancyGrid` |
| 内容 | 静态 + 动态合并占用 |

### 3D 网格
| 属性 | 值 |
|------|-----|
| 话题名 | `/nvblox_node/mesh` |
| 类型 | `nvblox_msgs/msg/Mesh` |
| 内容 | 增量式 3D 网格块 |
| 频率 | 5 Hz |

### 可视化标记
| 话题 | 类型 | 内容 |
|------|------|------|
| `/nvblox_node/workspace_bounds` | Marker | 工作空间边界框 |
| `/nvblox_node/esdf_slice_bounds` | Marker | ESDF 切片边界框 |
| `/nvblox_node/tsdf_layer_marker` | Marker | TSDF 层范围标记 |
| `/nvblox_node/shapes_to_clear` | MarkerArray | 地图清理区域 |

### 服务
| 服务 | 类型 | 用途 |
|------|------|------|
| `/nvblox_node/get_esdf_and_gradient` | EsdfAndGradients | 查询某点的 ESDF 值 |
| `/nvblox_node/save_map` | SaveMap | 保存地图到文件 |
| `/nvblox_node/load_map` | LoadMap | 从文件加载地图 |

## VSLAM 输出话题

| 话题 | 类型 | 内容 |
|------|------|------|
| `/visual_slam/tracking/odometry` | Odometry | 6-DOF 视觉里程计 |
| `/visual_slam/tracking/vo_path` | Path | VIO 轨迹 |
| `/visual_slam/tracking/slam_path` | Path | SLAM 优化轨迹 |
| `/visual_slam/tracking/vo_pose` | PoseStamped | 当前 VIO 位姿 |
| `/visual_slam/tracking/vo_pose_covariance` | PoseWithCovarianceStamped | 带协方差的位姿 |

## 相机输入话题（宿主机）

| 话题 | 类型 | 编码 | 分辨率 | 频率 |
|------|------|------|--------|------|
| `/camera/left_ir/image_raw` | Image | mono8 | 848×480 | 30Hz |
| `/camera/right_ir/image_raw` | Image | mono8 | 848×480 | 30Hz |
| `/camera/depth/image_raw` | Image | 16UC1 | 848×480 | 30Hz |
| `/camera/color/image_raw` | Image | RGB8 | 1280×720 | 30Hz |
| `/camera/accel/sample` | Imu | - | - | 200Hz |
| `/camera/gyro/sample` | Imu | - | - | 200Hz |
