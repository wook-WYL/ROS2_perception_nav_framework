"""
navigation_pipeline.launch.py — Complete Navigation Pipeline.

Orchestrates:
  1. Costmap Bridge (Nvblox → Nav2 map + optional depth→scan)
  2. Nav2 Stack (planner + controller + behavior tree + costmaps)
  3. Robot Controller (cmd_vel → motor commands)

Prerequisites:
  - Visual SLAM running (provides /tf, /odom)
  - Nvblox running (provides /nvblox_node/map_slice)
  - Depth camera running (provides /camera/depth/points for local costmap)

Usage:
  # Full navigation pipeline
  ros2 launch navigation navigation_pipeline.launch.py

  # Without depth→scan (use pointcloud for local costmap)
  ros2 launch navigation navigation_pipeline.launch.py enable_depth_scan:=false
"""
import os
from launch import LaunchDescription
from launch.actions import (
    DeclareLaunchArgument, LogInfo, TimerAction,
    IncludeLaunchDescription
)
from launch.conditions import IfCondition
from launch.substitutions import LaunchConfiguration
from launch.launch_description_sources import PythonLaunchDescriptionSource


def _find_ws_root(launch_dir):
    d = launch_dir
    for _ in range(6):
        if os.path.isfile(os.path.join(d, "config", "nav2", "nav2_params.yaml")):
            return d
        d = os.path.dirname(d)
    return "/workspaces/ros2_framework"


_WS = _find_ws_root(os.path.dirname(os.path.realpath(__file__)))
_NAV2_PARAMS = os.path.join(_WS, "config", "nav2", "nav2_params.yaml")


def generate_launch_description():
    # -- Arguments ------------------------------------------------------------
    namespace = LaunchConfiguration("namespace")
    use_sim_time = LaunchConfiguration("use_sim_time")
    enable_depth_scan = LaunchConfiguration("enable_depth_scan")
    enable_costmap_bridge = LaunchConfiguration("enable_costmap_bridge")
    enable_nav2 = LaunchConfiguration("enable_nav2")
    enable_control = LaunchConfiguration("enable_control")
    params_file = LaunchConfiguration("params_file")

    args = [
        DeclareLaunchArgument("namespace", default_value=""),
        DeclareLaunchArgument("use_sim_time", default_value="false"),
        DeclareLaunchArgument("enable_costmap_bridge", default_value="true"),
        DeclareLaunchArgument("enable_depth_scan", default_value="false"),
        DeclareLaunchArgument("enable_nav2", default_value="true"),
        DeclareLaunchArgument("enable_control", default_value="false"),
        # If not overridden, use the workspace-discovered default path.
        DeclareLaunchArgument("params_file", default_value=_NAV2_PARAMS),
    ]

    # -- Sub-launch paths (same directory) -------------------------------------
    pkg_nav_dir = os.path.dirname(os.path.realpath(__file__))

    costmap_bridge_launch = os.path.join(pkg_nav_dir, "costmap_bridge.launch.py")
    nav2_launch = os.path.join(pkg_nav_dir, "nav2_bringup.launch.py")
    control_launch = os.path.join(
        pkg_nav_dir, "..", "control", "control_bringup.launch.py"
    )

    # -- Stage 1: Costmap Bridge (t=0) ----------------------------------------
    costmap_bridge = IncludeLaunchDescription(
        PythonLaunchDescriptionSource(costmap_bridge_launch),
        condition=IfCondition(enable_costmap_bridge),
        launch_arguments={
            "nvblox_map_topic": "/nvblox_node/static_map_slice",
            "output_map_topic": "/map",
            "enable_depth_scan": enable_depth_scan,
        }.items(),
    )

    # -- Stage 2: Nav2 Stack (t=2s, needs /map from bridge) -------------------
    nav2 = IncludeLaunchDescription(
        PythonLaunchDescriptionSource(nav2_launch),
        condition=IfCondition(enable_nav2),
        launch_arguments={
            "params_file": params_file,       # resolved default or user override
            "use_sim_time": use_sim_time,
            "autostart": "true",
            "namespace": namespace,
        }.items(),
    )

    # -- Stage 3: Robot Controller (t=3s, needs Nav2 cmd_vel) -----------------
    control = IncludeLaunchDescription(
        PythonLaunchDescriptionSource(control_launch),
        condition=IfCondition(enable_control),
    )

    ld = LaunchDescription(args)

    ld.add_action(LogInfo(msg=["[Navigation Pipeline] Starting..."]))
    ld.add_action(LogInfo(msg=["[Navigation Pipeline] Params: ", params_file]))
    ld.add_action(costmap_bridge)
    ld.add_action(TimerAction(period=2.0, actions=[nav2]))
    ld.add_action(TimerAction(period=3.0, actions=[control]))
    ld.add_action(
        LogInfo(msg=["[Navigation Pipeline] Complete. Ready for 2D Goal."])
    )

    return ld
