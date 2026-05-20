"""
nvblox_debug.launch.py — Nvblox Debug & Visualization.

Launches Nvblox with verbose console output and debug visualization.
Useful for parameter tuning and troubleshooting.

Runs INSIDE the isaac_ros_dev-aarch64 Docker container.

Usage:
  ros2 launch mapping nvblox_debug.launch.py
  ros2 launch mapping nvblox_debug.launch.py voxel_size:=0.03
  ros2 launch mapping nvblox_debug.launch.py depth_image:=/my_camera/depth
"""
from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument, LogInfo
from launch.substitutions import LaunchConfiguration, PathJoinSubstitution
from launch_ros.actions import ComposableNodeContainer
from launch_ros.descriptions import ComposableNode
from launch_ros.substitutions import FindPackageShare


def generate_launch_description():
    depth_image = LaunchConfiguration("depth_image")
    depth_info = LaunchConfiguration("depth_info")
    voxel_size = LaunchConfiguration("voxel_size")
    use_sim_time = LaunchConfiguration("use_sim_time")

    args = [
        DeclareLaunchArgument("depth_image",
                              default_value="/camera/depth/image_raw"),
        DeclareLaunchArgument("depth_info",
                              default_value="/camera/depth/camera_info"),
        DeclareLaunchArgument("voxel_size", default_value="0.05"),
        DeclareLaunchArgument("use_sim_time", default_value="false"),
    ]

    nvblox_base = PathJoinSubstitution([
        FindPackageShare("nvblox_mapping"), "config", "nvblox_base.yaml"
    ])
    nvblox_gemini = PathJoinSubstitution([
        FindPackageShare("nvblox_mapping"), "config", "nvblox_gemini335l.yaml"
    ])

    nvblox_node = ComposableNode(
        name="nvblox_node",
        package="nvblox_ros",
        plugin="nvblox::NvbloxNode",
        parameters=[nvblox_base, nvblox_gemini, {
            "voxel_size": voxel_size,
            "use_sim_time": use_sim_time,
            "use_color": False,
            "use_lidar": False,
            # Verbose debug output
            "print_rates_to_console": True,
            "print_timings_to_console": True,
            "print_delays_to_console": True,
            "print_queue_drops_to_console": True,
            "print_statistics_on_console_period_ms": 5000,
            # Max rates for debugging
            "integrate_depth_rate_hz": 30.0,
            "update_mesh_rate_hz": 10.0,
            "update_esdf_rate_hz": 10.0,
            "publish_layer_rate_hz": 10.0,
            "publish_debug_vis_rate_hz": 5.0,
        }],
        remappings=[
            ("camera_0/depth/image", depth_image),
            ("camera_0/depth/camera_info", depth_info),
        ],
    )

    container = ComposableNodeContainer(
        name="nvblox_debug_container",
        namespace="",
        package="rclcpp_components",
        executable="component_container_mt",
        composable_node_descriptions=[nvblox_node],
        output="screen",
        arguments=["--ros-args", "--log-level", "debug"],
    )

    ld = LaunchDescription(args)
    ld.add_action(container)
    ld.add_action(LogInfo(msg=["[Nvblox Debug] Verbose TSDF/ESDF reconstruction."]))
    ld.add_action(LogInfo(msg=["[Nvblox Debug] Voxel: ", voxel_size,
                               " | Depth: ", depth_image]))
    return ld
