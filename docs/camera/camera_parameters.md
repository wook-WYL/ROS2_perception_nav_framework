# Gemini 335L Parameter Reference

## Parameter Categories

### Device Identity
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `camera_name` | string | `"camera"` | ROS namespace for all topics |
| `serial_number` | string | `""` | Specific device serial (empty = any) |
| `device_num` | int | `1` | Number of devices to open |
| `uvc_backend` | string | `"libuvc"` | `libuvc` or `v4l2` |
| `connection_delay` | int | `10` | Reopen delay (ms) |
| `device_preset` | string | `"Default"` | See depth presets below |
| `time_domain` | string | `"global"` | `global`, `device`, `system` |
| `enable_sync_host_time` | bool | `true` | Sync host time |
| `enable_ldp` | bool | `true` | Laser Doppler Projector |
| `log_level` | string | `"none"` | `debug`, `info`, `warning`, `error`, `none` |

### Stream Control
| Parameter | Type | Default | Stream |
|-----------|------|---------|--------|
| `enable_color` | bool | `true` | RGB |
| `enable_depth` | bool | `true` | Depth |
| `enable_left_ir` | bool | `true` | Left IR |
| `enable_right_ir` | bool | `true` | Right IR |
| `enable_accel` | bool | `true` | Accelerometer |
| `enable_gyro` | bool | `true` | Gyroscope |

### Stream Resolution & Format
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `color_width` | int | `0` | 0 = default (640) |
| `color_height` | int | `0` | 0 = default (480) |
| `color_fps` | int | `0` | 0 = default (30) |
| `color_format` | string | `"ANY"` | `RGB8`, `YUYV`, `ANY` |
| `depth_width` | int | `0` | 0 = default (640) |
| `depth_height` | int | `0` | 0 = default (400) |
| `depth_fps` | int | `0` | 0 = default (30) |
| `depth_format` | string | `"ANY"` | `Y16`, `ANY` |
| `left_ir_width` | int | `0` | 0 = default |
| `left_ir_height` | int | `0` | 0 = default |
| `left_ir_fps` | int | `0` | 0 = default |
| `left_ir_format` | string | `"ANY"` | `Y8`, `ANY` |
| `right_ir_width` | int | `0` | 0 = default |
| `right_ir_height` | int | `0` | 0 = default |
| `right_ir_fps` | int | `0` | 0 = default |
| `right_ir_format` | string | `"ANY"` | `Y8`, `ANY` |

### Depth Configuration
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `depth_registration` | bool | `true` | Align depth to color frame |
| `align_mode` | string | `"HW"` | `HW` = hardware, `SW` = software |
| `enable_depth_scale` | bool | `true` | Apply depth unit scale |
| `depth_precision` | string | `"1mm"` | `1mm`, `0.8mm`, `0.4mm`, `0.2mm`, `0.1mm` |
| `enable_laser` | bool | `true` | IR projector |
| `laser_energy_level` | int | `-1` | -1 = default, 0-255 |

### Depth Presets
| Preset | Best for | Characteristics |
|--------|----------|-----------------|
| `Default` | General use | Balanced |
| `Hand` | Hand tracking | Close range, fast |
| `HighAccuracy` | Static scenes, SLAM | Lower noise, may drop frames |
| `HighDensity` | Dense reconstruction | More points, more noise |
| `MediumDensity` | Balanced | Between Default and HighDensity |

### Depth Filters
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `enable_noise_removal_filter` | bool | `true` | Speckle noise removal |
| `noise_removal_filter_min_diff` | int | `256` | Minimum depth difference |
| `noise_removal_filter_max_size` | int | `80` | Maximum speckle size |
| `enable_decimation_filter` | bool | `false` | Downsample depth |
| `enable_threshold_filter` | bool | `false` | Depth range clipping |
| `enable_spatial_filter` | bool | `false` | Spatial smoothing |
| `enable_temporal_filter` | bool | `false` | Temporal smoothing |
| `enable_hole_filling_filter` | bool | `false` | Fill holes in depth |
| `enable_hdr_merge` | bool | `false` | HDR depth merging |

### Point Cloud
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `enable_point_cloud` | bool | `true` | Publish PointCloud2 |
| `enable_colored_point_cloud` | bool | `true` | RGB-colored point cloud |
| `point_cloud_qos` | string | `"SENSOR_DATA"` | QoS profile |
| `cloud_frame_id` | string | `"camera_depth_optical_frame"` | Frame for point cloud |
| `ordered_pc` | bool | `false` | Ordered point cloud |

### IMU
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `accel_rate` | string | `"200hz"` | Accelerometer rate |
| `accel_range` | string | `"4g"` | Accelerometer range |
| `gyro_rate` | string | `"200hz"` | Gyroscope rate |
| `gyro_range` | string | `"1000dps"` | Gyroscope range |
| `linear_accel_cov` | float | `0.01` | Linear accel covariance |
| `angular_vel_cov` | float | `0.01` | Angular vel covariance |

### TF
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `publish_tf` | bool | `true` | Publish camera TF frames |
| `tf_publish_rate` | float | `30.0` | TF publish rate (Hz) |

### ROS Communication
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `color_qos` | string | `"SENSOR_DATA"` | Color image QoS |
| `depth_qos` | string | `"SENSOR_DATA"` | Depth image QoS |
| `left_ir_qos` | string | `"SENSOR_DATA"` | Left IR QoS |
| `right_ir_qos` | string | `"SENSOR_DATA"` | Right IR QoS |
| `color_camera_info_qos` | string | `"SENSOR_DATA"` | Color info QoS |
| `depth_camera_info_qos` | string | `"SENSOR_DATA"` | Depth info QoS |

QoS options: `SYSTEM_DEFAULT`, `DEFAULT`, `PARAMETER_EVENTS`, `SERVICES_DEFAULT`, `PARAMETERS`, `SENSOR_DATA`

### Image Transport Plugins
| Parameter | Default |
|-----------|---------|
| `color.image_raw.enable_pub_plugins` | `["image_transport/compressed", "image_transport/raw", "image_transport/theora"]` |
| `depth.image_raw.enable_pub_plugins` | `["image_transport/compressedDepth", "image_transport/raw"]` |
| `left_ir.image_raw.enable_pub_plugins` | `["image_transport/compressed", "image_transport/raw", "image_transport/theora"]` |
| `right_ir.image_raw.enable_pub_plugins` | `["image_transport/compressed", "image_transport/raw", "image_transport/theora"]` |
