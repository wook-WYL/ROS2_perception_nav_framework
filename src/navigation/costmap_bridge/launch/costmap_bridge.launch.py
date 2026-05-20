"""costmap_bridge.launch.py — Bridges Nvblox → Nav2 costmap inputs.

Launches:
  1. map_bridge:     /nvblox_node/map_slice → /map (TRANSIENT_LOCAL)
  2. depth_to_scan:  /camera/depth/image_raw → /scan (optional, for LiDAR-free robots)

Usage:
  ros2 launch costmap_bridge costmap_bridge.launch.py
  ros2 launch costmap_bridge costmap_bridge.launch.py enable_depth_scan:=true
"""
from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument, LogInfo
from launch.conditions import IfCondition
from launch.substitutions import LaunchConfiguration
from launch_ros.actions import Node


def generate_launch_description():
    # -- Map bridge arguments --------------------------------------------------
    nvblox_map_topic = LaunchConfiguration("nvblox_map_topic")
    output_map_topic = LaunchConfiguration("output_map_topic")
    map_publish_rate = LaunchConfiguration("map_publish_rate")
    global_frame = LaunchConfiguration("global_frame")

    # -- Depth→Scan arguments -------------------------------------------------
    enable_depth_scan = LaunchConfiguration("enable_depth_scan")
    depth_topic = LaunchConfiguration("depth_topic")
    scan_topic = LaunchConfiguration("scan_topic")

    args = [
        DeclareLaunchArgument("nvblox_map_topic",
                              default_value="/nvblox_node/map_slice"),
        DeclareLaunchArgument("output_map_topic", default_value="/map"),
        DeclareLaunchArgument("map_publish_rate", default_value="5.0"),
        DeclareLaunchArgument("global_frame", default_value="map"),
        DeclareLaunchArgument("enable_depth_scan", default_value="false"),
        DeclareLaunchArgument("depth_topic",
                              default_value="/camera/depth/image_raw"),
        DeclareLaunchArgument("scan_topic", default_value="/scan"),
    ]

    # -- Map Bridge Node -------------------------------------------------------
    map_bridge = Node(
        package="costmap_bridge",
        executable="map_bridge",
        name="map_bridge",
        parameters=[{
            "input_topic": nvblox_map_topic,
            "output_topic": output_map_topic,
            "global_frame": global_frame,
            "publish_rate": map_publish_rate,
        }],
        output="screen",
    )

    # -- Depth→Scan Node (optional) --------------------------------------------
    depth_to_scan = Node(
        package="costmap_bridge",
        executable="depth_to_scan",
        name="depth_to_scan",
        condition=IfCondition(enable_depth_scan),
        parameters=[{
            "depth_topic": depth_topic,
            "scan_topic": scan_topic,
            "scan_frame": "camera_depth_optical_frame",
            "range_min": 0.2,
            "range_max": 5.0,
            "scan_height": 5,
            "angle_min": -1.0472,
            "angle_max": 1.0472,
            "angle_increment": 0.01,
            "publish_rate": 10.0,
        }],
        output="screen",
    )

    ld = LaunchDescription(args)
    ld.add_action(map_bridge)
    ld.add_action(depth_to_scan)
    ld.add_action(LogInfo(msg=["[Costmap Bridge] Nvblox→Nav2 bridge started."]))
    ld.add_action(LogInfo(msg=["[Costmap Bridge] Map: ", nvblox_map_topic,
                               " → ", output_map_topic]))
    return ld
