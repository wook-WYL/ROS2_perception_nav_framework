"""
nav_bringup.launch.py — Navigation module entry point.

Delegates to the full navigation pipeline:
  costmap_bridge → Nav2 stack → robot controller

Usage:
  ros2 launch navigation nav_bringup.launch.py
  ros2 launch navigation nav_bringup.launch.py params_file:=/path/to/params.yaml
"""
import os
from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument, LogInfo, IncludeLaunchDescription
from launch.substitutions import LaunchConfiguration
from launch.launch_description_sources import PythonLaunchDescriptionSource


def generate_launch_description() -> LaunchDescription:
    params_file = LaunchConfiguration("params_file")
    use_sim_time = LaunchConfiguration("use_sim_time")

    args = [
        DeclareLaunchArgument("params_file", default_value="",
                              description="Path to Nav2 params YAML"),
        DeclareLaunchArgument("use_sim_time", default_value="false"),
    ]

    pipeline_launch = IncludeLaunchDescription(
        PythonLaunchDescriptionSource([
            os.path.dirname(__file__), "/navigation_pipeline.launch.py"
        ]),
        launch_arguments={
            "params_file": params_file,
            "use_sim_time": use_sim_time,
            "enable_costmap_bridge": "true",
            "enable_nav2": "true",
            "enable_control": "true",
        }.items(),
    )

    ld = LaunchDescription(args)
    ld.add_action(pipeline_launch)
    ld.add_action(LogInfo(msg=["[Navigation] Full navigation pipeline started."]))
    return ld
