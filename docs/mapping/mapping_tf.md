---
status: current
last_verified: 2026-07-09
---

# Mapping TF Reference

> Nvblox 建图所需的坐标变换

---

## Required TF Tree

Nvblox 需要以下 TF 链来将深度图投影到世界坐标系：

```
map ──→ odom ──→ base_link ──→ camera_link
```

## Publishers

| Transform | Provided By | Status |
|-----------|-------------|--------|
| `map` → `odom` | Visual SLAM | Required |
| `odom` → `base_link` | Visual SLAM | Required |
| `base_link` → `camera_link` | sensors_bringup (static TF) | Required |

## Nvblox Frame Configuration

```yaml
# nvblox_base.yaml
global_frame: "map"
robot_frame: "base_link"
map_clearing_frame_id: "camera_link"
use_tf_transforms: true
```

## Verification

```bash
# Must succeed — if not, Nvblox cannot project depth
ros2 run tf2_ros tf2_echo map base_link

# Must succeed — if not, Nvblox has wrong sensor pose
ros2 run tf2_ros tf2_echo base_link camera_link

# Check Nvblox output frame_id
ros2 topic echo /nvblox_node/map_slice --once | grep frame_id
# Expected: frame_id: map
```
