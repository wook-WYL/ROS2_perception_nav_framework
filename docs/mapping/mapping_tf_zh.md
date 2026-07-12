---
status: current
last_verified: 2026-07-09
translated_from: docs/mapping/mapping_tf.md
translated_date: 2026-07-09
---

# 建图 TF 参考（中文版）

> Nvblox 建图所需的坐标变换

---

## 必需的 TF 链

```
map ──→ odom ──→ base_link ──→ camera_link
```

## 发布者

| 变换 | 提供者 | 状态 |
|------|--------|------|
| `map` → `odom` | Visual SLAM | 必需 |
| `odom` → `base_link` | Visual SLAM | 必需 |
| `base_link` → `camera_link` | sensors_bringup（静态 TF） | 必需 |

## Nvblox 坐标配置

```yaml
global_frame: "map"
robot_frame: "base_link"
map_clearing_frame_id: "camera_link"
use_tf_transforms: true
```

## 验证

```bash
ros2 run tf2_ros tf2_echo map base_link       # 必须成功
ros2 run tf2_ros tf2_echo base_link camera_link  # 必须成功
ros2 topic echo /nvblox_node/map_slice --once | grep frame_id
# 期望: frame_id: map
```
