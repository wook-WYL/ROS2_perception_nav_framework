"""
control_bringup.launch.py — Control Module.

Converts nav2 cmd_vel to robot-specific motor commands.
"""
from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument, LogInfo
from launch.substitutions import LaunchConfiguration, PathJoinSubstitution
from launch_ros.actions import Node
from launch_ros.substitutions import FindPackageShare


def generate_launch_description() -> LaunchDescription:
    use_sim_time = LaunchConfiguration("use_sim_time")

    args = [
        DeclareLaunchArgument("use_sim_time", default_value="false"),
    ]

    controller_node = Node(
        package="robot_controller",
        executable="controller_node",
        name="robot_controller",
        parameters=[PathJoinSubstitution([
            FindPackageShare("robot_controller"), "config", "controller_params.yaml"
        ]), {
            "use_sim_time": use_sim_time,
        }],
    )

    ld = LaunchDescription(args)
    ld.add_action(controller_node)
    ld.add_action(LogInfo(msg=["[Control] Robot controller launched."]))
    return ld
