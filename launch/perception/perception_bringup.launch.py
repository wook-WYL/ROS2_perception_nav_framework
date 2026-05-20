"""
perception_bringup.launch.py — Perception module.

Launches Visual SLAM and Nvblox. Each can be toggled independently.

Usage:
  ros2 launch perception perception_bringup.launch.py
  ros2 launch perception perception_bringup.launch.py enable_vslam:=false
  ros2 launch perception perception_bringup.launch.py enable_nvblox:=true
"""
from launch import LaunchDescription
from launch.actions import (
    DeclareLaunchArgument, LogInfo, TimerAction,
    IncludeLaunchDescription, GroupAction
)
from launch.conditions import IfCondition
from launch.substitutions import LaunchConfiguration
from launch.launch_description_sources import PythonLaunchDescriptionSource
from launch_ros.substitutions import FindPackageShare


def generate_launch_description() -> LaunchDescription:
    enable_vslam = LaunchConfiguration("enable_vslam")
    enable_nvblox = LaunchConfiguration("enable_nvblox")
    use_sim_time = LaunchConfiguration("use_sim_time")

    args = [
        DeclareLaunchArgument("enable_vslam", default_value="true"),
        DeclareLaunchArgument("enable_nvblox", default_value="true"),
        DeclareLaunchArgument("use_sim_time", default_value="false"),
    ]

    vslam_launch = IncludeLaunchDescription(
        PythonLaunchDescriptionSource([
            FindPackageShare("visual_slam"), "/launch/visual_slam_bringup.launch.py"
        ]),
        condition=IfCondition(enable_vslam),
    )

    nvblox_launch = IncludeLaunchDescription(
        PythonLaunchDescriptionSource([
            FindPackageShare("nvblox_mapping"), "/launch/nvblox_bringup.launch.py"
        ]),
        condition=IfCondition(enable_nvblox),
    )

    ld = LaunchDescription(args)
    ld.add_action(vslam_launch)
    ld.add_action(TimerAction(period=3.0, actions=[nvblox_launch]))
    ld.add_action(LogInfo(msg=["[Perception] Module launched."]))
    return ld
