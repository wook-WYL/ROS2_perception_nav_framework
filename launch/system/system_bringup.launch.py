"""
system_bringup.launch.py — Top-level system launch.

Orchestrates all modules. Each module is launched via IncludeLaunchDescription,
so they can also be launched independently.

Usage:
  # Full system (from workspace root inside container)
  ros2 launch /workspaces/ros2_framework/launch/system/system_bringup.launch.py

  # Or cd to launch/ directory first, then:
  # cd /workspaces/ros2_framework/launch
  # ros2 launch system system_bringup.launch.py

  # With robot namespace
  ros2 launch /workspaces/ros2_framework/launch/system/system_bringup.launch.py robot_namespace:=robot_0

  # Selective modules
  ros2 launch /workspaces/ros2_framework/launch/system/system_bringup.launch.py enable_perception:=false
"""
from launch import LaunchDescription
from launch.actions import (
    DeclareLaunchArgument, GroupAction, IncludeLaunchDescription,
    LogInfo, TimerAction
)
from launch.conditions import IfCondition
from launch.substitutions import LaunchConfiguration
from launch_ros.actions import (
    PushRosNamespace
)
from launch.launch_description_sources import PythonLaunchDescriptionSource
import os


def generate_launch_description() -> LaunchDescription:
    # -- Declare arguments ----------------------------------------------------
    robot_namespace = LaunchConfiguration("robot_namespace")
    use_sim_time = LaunchConfiguration("use_sim_time")
    enable_drivers = LaunchConfiguration("enable_drivers")
    enable_perception = LaunchConfiguration("enable_perception")
    enable_navigation = LaunchConfiguration("enable_navigation")
    enable_control = LaunchConfiguration("enable_control")
    enable_monitor = LaunchConfiguration("enable_monitor")
    world_frame = LaunchConfiguration("world_frame")

    args = [
        DeclareLaunchArgument("robot_namespace", default_value="robot_0"),
        DeclareLaunchArgument("use_sim_time", default_value="false"),
        DeclareLaunchArgument("enable_drivers", default_value="true"),
        DeclareLaunchArgument("enable_perception", default_value="true"),
        DeclareLaunchArgument("enable_navigation", default_value="true"),
        DeclareLaunchArgument("enable_control", default_value="false"),
        DeclareLaunchArgument("enable_monitor", default_value="true"),
        DeclareLaunchArgument("world_frame", default_value="map"),
    ]

    # -- Load sub-launch paths ------------------------------------------------
    pkg_launch_dir = os.path.dirname(__file__)

    drivers_launch = os.path.join(pkg_launch_dir, "..", "drivers",
                                   "sensors_bringup.launch.py")
    perception_launch = os.path.join(pkg_launch_dir, "..", "perception",
                                      "perception_bringup.launch.py")
    nav_launch = os.path.join(pkg_launch_dir, "..", "navigation",
                               "nav_bringup.launch.py")
    control_launch = os.path.join(pkg_launch_dir, "..", "control",
                                   "control_bringup.launch.py")
    monitor_launch = os.path.join(pkg_launch_dir, "..", "debug",
                                   "monitor_bringup.launch.py")

    # -- Module groups (namespaced) -------------------------------------------
    # Order matters: drivers → perception → navigation → control
    # Each in its own namespace to avoid name collisions.

    driver_group = GroupAction(
        condition=IfCondition(enable_drivers),
        actions=[
            PushRosNamespace(robot_namespace),
            LogInfo(msg=["[System] Starting sensor drivers..."]),
            IncludeLaunchDescription(PythonLaunchDescriptionSource(drivers_launch)),
        ],
    )

    perception_group = GroupAction(
        condition=IfCondition(enable_perception),
        actions=[
            PushRosNamespace(robot_namespace),
            LogInfo(msg=["[System] Starting perception stack..."]),
            IncludeLaunchDescription(PythonLaunchDescriptionSource(perception_launch)),
        ],
    )

    navigation_group = GroupAction(
        condition=IfCondition(enable_navigation),
        actions=[
            PushRosNamespace(robot_namespace),
            LogInfo(msg=["[System] Starting navigation stack..."]),
            IncludeLaunchDescription(PythonLaunchDescriptionSource(nav_launch)),
        ],
    )

    control_group = GroupAction(
        condition=IfCondition(enable_control),
        actions=[
            PushRosNamespace(robot_namespace),
            LogInfo(msg=["[System] Starting controller..."]),
            IncludeLaunchDescription(PythonLaunchDescriptionSource(control_launch)),
        ],
    )

    monitor_group = GroupAction(
        condition=IfCondition(enable_monitor),
        actions=[
            PushRosNamespace(robot_namespace),
            LogInfo(msg=["[System] Starting system monitor..."]),
            IncludeLaunchDescription(PythonLaunchDescriptionSource(monitor_launch)),
        ],
    )

    # -- Staggered startup to respect dependency order ------------------------
    ld = LaunchDescription(args)

    # Drivers start first (t=0)
    ld.add_action(driver_group)

    # Perception after 2s (needs camera topics)
    ld.add_action(TimerAction(period=2.0, actions=[perception_group]))

    # Navigation after 4s (needs odom + map)
    ld.add_action(TimerAction(period=4.0, actions=[navigation_group]))

    # Control after 5s (needs Nav2 output)
    ld.add_action(TimerAction(period=5.0, actions=[control_group]))

    # Monitor last (t=6s)
    ld.add_action(TimerAction(period=6.0, actions=[monitor_group]))

    ld.add_action(LogInfo(msg=["[System] All modules launched."]))

    return ld
