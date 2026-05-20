# Mapping Topics Reference — Nvblox + VSLAM

## Topic Map

```
Camera (Host)                    VSLAM (Docker)              Nvblox (Docker)
─────────────                    ──────────────              ────────────────
/camera/left_ir/image_raw ─────→ visual_slam/image_0
/camera/left_ir/camera_info ───→ visual_slam/camera_info_0
/camera/right_ir/image_raw ────→ visual_slam/image_1
/camera/right_ir/camera_info ──→ visual_slam/camera_info_1
/camera/depth/image_raw ─────────────────────────────────→ camera_0/depth/image
/camera/depth/camera_info ────────────────────────────────→ camera_0/depth/camera_info
                                   /tf ──────────────────→ /tf (subscribe)
                                   /visual_slam/tracking/odometry
                                   /visual_slam/tracking/vo_path
                                   /visual_slam/tracking/slam_path
                                                                 /nvblox_node/tsdf_layer
                                                                 /nvblox_node/color_layer
                                                                 /nvblox_node/static_esdf_pointcloud
                                                                 /nvblox_node/mesh
                                                                 /nvblox_node/static_map_slice
                                                                 /nvblox_node/static_occupancy_grid
                                                                 /nvblox_node/combined_occupancy_grid
                                                                 /nvblox_node/workspace_bounds
                                                                 /nvblox_node/esdf_slice_bounds
```

## Input Topics (to Nvblox)

### Depth Image
| Property | Value |
|----------|-------|
| Topic | `/camera/depth/image_raw` |
| Type | `sensor_msgs/msg/Image` |
| Encoding | `16UC1` (16-bit unsigned, mm) |
| Resolution | 848 × 480 |
| Rate | 30 Hz |
| frame_id | `camera_color_optical_frame` |
| QoS | SENSOR_DATA |

Nvblox remaps: `camera_0/depth/image` → `/camera/depth/image_raw`

### Depth Camera Info
| Property | Value |
|----------|-------|
| Topic | `/camera/depth/camera_info` |
| Type | `sensor_msgs/msg/CameraInfo` |
| frame_id | `camera_color_optical_frame` |
| distortion_model | plumb_bob |

Nvblox remaps: `camera_0/depth/camera_info` → `/camera/depth/camera_info`

### TF (Pose)
| Property | Value |
|----------|-------|
| Topic | `/tf` |
| Type | `tf2_msgs/msg/TFMessage` |
| Required chain | `map` → `odom` → `base_link` → `camera_link` |
| Publisher | Isaac ROS Visual SLAM + Camera Driver |
| Rate | 30 Hz (dynamic) |

### TF Static
| Property | Value |
|----------|-------|
| Topic | `/tf_static` |
| Required | `base_link` → `camera_link` (mount offset) |
| Offset | x=0.15, y=0.0, z=0.35 |

## Output Topics (from Nvblox)

### TSDF Voxel Layer
| Property | Value |
|----------|-------|
| Topic | `/nvblox_node/tsdf_layer` |
| Type | `nvblox_msgs/msg/VoxelBlockLayer` |
| Content | TSDF voxel blocks (5cm) |
| RViz Plugin | `nvblox_rviz_plugin/NvbloxVoxelBlockLayer` |

### Color Voxel Layer
| Property | Value |
|----------|-------|
| Topic | `/nvblox_node/color_layer` |
| Type | `nvblox_msgs/msg/VoxelBlockLayer` |
| Content | Color-integrated TSDF (when use_color: true) |

### ESDF Slice PointCloud
| Property | Value |
|----------|-------|
| Topic | `/nvblox_node/static_esdf_pointcloud` |
| Type | `sensor_msgs/msg/PointCloud2` |
| Content | 2D ESDF slice as colored point cloud |
| frame_id | `map` |
| Rate | 10 Hz |
| Usage | RViz visualization of ESDF distances |

### Distance Map Slice (Nav2 Input)
| Property | Value |
|----------|-------|
| Topic | `/nvblox_node/static_map_slice` |
| Type | `nvblox_msgs/msg/DistanceMapSlice` |
| Content | 2D ESDF distance values |
| Usage | Convert to Nav2 costmap |

### Occupancy Grid
| Property | Value |
|----------|-------|
| Topic | `/nvblox_node/static_occupancy_grid` |
| Type | `nav_msgs/msg/OccupancyGrid` |
| Content | Binary occupancy (0-100) |
| Usage | Direct Nav2 costmap input |

### Combined Occupancy Grid
| Property | Value |
|----------|-------|
| Topic | `/nvblox_node/combined_occupancy_grid` |
| Type | `nav_msgs/msg/OccupancyGrid` |
| Content | Combined static + dynamic occupancy |

### Mesh
| Property | Value |
|----------|-------|
| Topic | `/nvblox_node/mesh` |
| Type | `nvblox_msgs/msg/Mesh` |
| Content | Incremental 3D mesh blocks |
| Rate | 5 Hz |
| RViz Plugin | `nvblox_rviz_plugin/NvbloxMesh` |

### Visualization Markers
| Topic | Type | Content |
|-------|------|---------|
| `/nvblox_node/workspace_bounds` | Marker | Workspace boundary box |
| `/nvblox_node/esdf_slice_bounds` | Marker | ESDF slice boundary box |
| `/nvblox_node/tsdf_layer_marker` | Marker | TSDF layer bounds |
| `/nvblox_node/color_layer_marker` | Marker | Color layer bounds |
| `/nvblox_node/shapes_to_clear` | MarkerArray | Map clearing regions |

### Services
| Service | Type | Purpose |
|---------|------|---------|
| `/nvblox_node/get_esdf_and_gradient` | EsdfAndGradients | Query ESDF at a point |
| `/nvblox_node/save_map` | SaveMap | Save map to file |
| `/nvblox_node/load_map` | LoadMap | Load map from file |

## VSLAM Output Topics

| Topic | Type | Content |
|-------|------|---------|
| `/visual_slam/tracking/odometry` | Odometry | 6-DOF visual odometry |
| `/visual_slam/tracking/vo_path` | Path | Visual odometry trajectory |
| `/visual_slam/tracking/slam_path` | Path | SLAM-optimized trajectory |
| `/visual_slam/tracking/vo_pose` | PoseStamped | Current VIO pose |
| `/visual_slam/tracking/vo_pose_covariance` | PoseWithCovarianceStamped | Pose with uncertainty |

## Camera Input Topics (Host)

| Topic | Type | Encoding | Resolution | Rate |
|-------|------|----------|------------|------|
| `/camera/left_ir/image_raw` | Image | mono8 | 848×480 | 30Hz |
| `/camera/left_ir/camera_info` | CameraInfo | - | - | - |
| `/camera/right_ir/image_raw` | Image | mono8 | 848×480 | 30Hz |
| `/camera/right_ir/camera_info` | CameraInfo | - | - | - |
| `/camera/depth/image_raw` | Image | 16UC1 | 848×480 | 30Hz |
| `/camera/depth/camera_info` | CameraInfo | - | - | - |
| `/camera/color/image_raw` | Image | RGB8 | 1280×720 | 30Hz |
| `/camera/color/camera_info` | CameraInfo | - | - | - |
| `/camera/accel/sample` | Imu | - | - | 200Hz |
| `/camera/gyro/sample` | Imu | - | - | 200Hz |
