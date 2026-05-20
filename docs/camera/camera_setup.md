# Gemini 335L Camera Setup Guide

## Hardware

| Property | Value |
|----------|-------|
| Model | Orbbec Gemini 335L |
| Type | Stereo depth camera (RGB + IR stereo + IMU) |
| Interface | USB 3.0 Type-C |
| PID | 0x0804 |
| Stereo baseline | ~95mm (measured from driver TF) |
| Depth range | 0.35m – 4.5m |
| RGB FoV | 77°H × 48°V |
| Depth FoV | 78°H × 50°V |
| Default resolution | 848×480 @ 30fps (IR/D), 1280×720 @ 30fps (RGB, with depth reg.) |

## Physical Connection

1. Connect Gemini 335L to Jetson Orin NX USB 3.0 port (blue)
2. Verify device detection:
   ```bash
   lsusb | grep -i orbbec
   # Expected: "2bc5:0804 Orbbec Gemini 335L"
   ```
3. Check USB speed:
   ```bash
   lsusb -t | grep -A2 orbbec
   # Should show 5000M (USB 3.0 SuperSpeed)
   ```

## Udev Rules

If the device is not accessible without sudo:
```bash
sudo cp /path/to/orbbec_camera/share/orbbec_camera/udev/99-obsensor-libusb.rules \
        /etc/udev/rules.d/
sudo udevadm control --reload-rules
sudo udevadm trigger
```

## Software Dependencies

- ROS2 Humble
- orbbec_camera (v2.5.4) — source build in workspace
- Orbbec SDK (libOrbbecSDK.so) — included with driver
- OpenCV, cv_bridge, image_transport

## Build

```bash
cd /home/jetson/workspaces/ros2_perception_nav_framework
source /opt/ros/humble/setup.bash
colcon build --packages-select orbbec_camera orbbec_camera_msgs camera_driver --symlink-install
source install/setup.bash
```

## Launch

### Standalone
```bash
# Default settings
ros2 launch camera_driver camera.launch.py

# High accuracy mode (better for SLAM)
ros2 launch camera_driver camera.launch.py depth_preset:=HighAccuracy

# Debug with console output
ros2 launch camera_driver camera.launch.py log_level:=info
```

### Via sensors bringup
```bash
ros2 launch system system_bringup.launch.py enable_perception:=false enable_navigation:=false
```

### Via convenience script
```bash
./scripts/run_camera.sh HighAccuracy true
```

## Verification

```bash
# Full automated test
./scripts/test_camera.sh

# Manual checks
./scripts/check_camera_topics.sh list
./scripts/check_camera_tf.sh check
```
