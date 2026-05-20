"""
monitor_bringup.launch.py — Debug & monitoring tools.
"""
from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument, LogInfo
from launch.substitutions import LaunchConfiguration
from launch_ros.actions import Node


def generate_launch_description() -> LaunchDescription:
    args = [
        DeclareLaunchArgument("enable_rviz", default_value="true"),
        DeclareLaunchArgument("enable_monitor", default_value="true"),
        DeclareLaunchArgument("rviz_config", default_value=""),
    ]

    rviz_node = Node(
        package="rviz2",
        executable="rviz2",
        name="rviz2",
        arguments=["-d", LaunchConfiguration("rviz_config")],
    )

    monitor_node = Node(
        package="system_monitor",
        executable="monitor_node",
        name="system_monitor",
        output="screen",
    )

    ld = LaunchDescription(args)
    ld.add_action(rviz_node)
    ld.add_action(monitor_node)
    ld.add_action(LogInfo(msg=["[Debug] Monitor & RViz launched."]))
    return ld
