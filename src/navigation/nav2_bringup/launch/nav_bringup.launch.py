"""
nav_bringup.launch.py — Nav2 Navigation entry point (package-level).

Delegates to the project-level navigation_pipeline.launch.py.
This file enables: ros2 launch nav2_bringup nav_bringup.launch.py
"""
import os
from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument, LogInfo, IncludeLaunchDescription
from launch.substitutions import LaunchConfiguration
from launch.launch_description_sources import PythonLaunchDescriptionSource


# Locate project-level launch directory (walks up to workspace root)
def _find_project_launch_dir():
    d = os.path.dirname(os.path.realpath(__file__))
    for _ in range(6):
        candidate = os.path.join(d, "launch", "navigation", "navigation_pipeline.launch.py")
        if os.path.isfile(candidate):
            return os.path.dirname(candidate)
        d = os.path.dirname(d)
    # Fallback: try ROS2 workspace environment variable, then Docker standard path
    ws = os.environ.get("ISAAC_ROS_WS", "/workspaces/ros2_framework")
    return os.path.join(ws, "launch", "navigation")


_PROJECT_NAV_DIR = _find_project_launch_dir()


def generate_launch_description():
    params_file = LaunchConfiguration("params_file")
    use_sim_time = LaunchConfiguration("use_sim_time")

    args = [
        DeclareLaunchArgument("params_file", default_value="",
                              description="Path to Nav2 params YAML"),
        DeclareLaunchArgument("use_sim_time", default_value="false"),
    ]

    pipeline_launch = IncludeLaunchDescription(
        PythonLaunchDescriptionSource(
            os.path.join(_PROJECT_NAV_DIR, "navigation_pipeline.launch.py")
        ),
        launch_arguments={
            "params_file": params_file,
            "use_sim_time": use_sim_time,
        }.items(),
    )

    ld = LaunchDescription(args)
    ld.add_action(pipeline_launch)
    ld.add_action(LogInfo(msg=["[Nav2 Bringup] Full navigation pipeline started."]))
    return ld
