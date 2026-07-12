"""
costmap_bridge.launch.py — Nvblox → Nav2 Costmap Bridge.

Launches map_bridge and depth_to_scan as standalone Python processes
(filesystem paths, no ROS2 package dependency — avoids symlink issues
when built on host and run inside Docker).

Usage:
  ros2 launch navigation costmap_bridge.launch.py
  ros2 launch navigation costmap_bridge.launch.py enable_depth_scan:=true
"""
import os
from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument, LogInfo, ExecuteProcess
from launch.conditions import IfCondition
from launch.substitutions import LaunchConfiguration


def _find_ws_root(launch_file_dir):
    """Walk up to find workspace root (contains config/nav2/)."""
    d = launch_file_dir
    for _ in range(6):
        if os.path.isfile(os.path.join(d, "config", "nav2", "nav2_params.yaml")):
            return d
        d = os.path.dirname(d)
    return "/workspaces/ros2_framework"


_WS = _find_ws_root(os.path.dirname(os.path.realpath(__file__)))
_BRIDGE_DIR = os.path.join(
    _WS, "src", "navigation", "costmap_bridge", "costmap_bridge"
)
_MAP_BRIDGE = os.path.join(_BRIDGE_DIR, "map_bridge.py")
_DEPTH_SCAN = os.path.join(_BRIDGE_DIR, "depth_to_scan.py")


def generate_launch_description():
    nvblox_map_topic = LaunchConfiguration("nvblox_map_topic")
    output_map_topic = LaunchConfiguration("output_map_topic")
    enable_depth_scan = LaunchConfiguration("enable_depth_scan")

    args = [
        DeclareLaunchArgument("nvblox_map_topic",
                              default_value="/nvblox_node/static_map_slice"),
        DeclareLaunchArgument("output_map_topic", default_value="/map"),
        DeclareLaunchArgument("enable_depth_scan", default_value="false"),
    ]

    # -- map_bridge: /nvblox_node/map_slice → /map (TRANSIENT_LOCAL) ------------
    # Nested lists are flattened & substitutions resolved by the launch system.
    map_bridge = ExecuteProcess(
        name="map_bridge",
        cmd=["python3", _MAP_BRIDGE,
             "--ros-args",
             "-p", ["input_topic:=", nvblox_map_topic],
             "-p", ["output_topic:=", output_map_topic],
             "-p", "global_frame:=map",
             "-p", "publish_rate:=5.0",
             "-r", "__node:=map_bridge"],
        output="screen",
    )

    # -- depth_to_scan: /camera/depth/image_raw → /scan (optional) ---------------
    depth_to_scan = ExecuteProcess(
        name="depth_to_scan",
        cmd=["python3", _DEPTH_SCAN,
             "--ros-args",
             "-p", "depth_topic:=/camera/depth/image_raw",
             "-p", "scan_topic:=/scan",
             "-p", "range_min:=0.2",
             "-p", "range_max:=5.0",
             "-p", "scan_height:=5",
             "-p", "angle_min:=-1.0472",
             "-p", "angle_max:=1.0472",
             "-p", "angle_increment:=0.01",
             "-p", "publish_rate:=10.0",
             "-r", "__node:=depth_to_scan"],
        condition=IfCondition(enable_depth_scan),
        output="screen",
    )

    ld = LaunchDescription(args)
    ld.add_action(map_bridge)
    ld.add_action(depth_to_scan)
    ld.add_action(LogInfo(msg=["[Costmap Bridge] Map: ", nvblox_map_topic,
                               " → ", output_map_topic]))
    ld.add_action(LogInfo(msg=["[Costmap Bridge] Script: ", _MAP_BRIDGE]))
    return ld
