"""
nvblox_bringup.launch.py — Nvblox 3D Reconstruction for Gemini 335L.

GPU-accelerated TSDF/ESDF/Occupancy mapping.
Consumes depth from Gemini 335L + TF pose from Isaac ROS Visual SLAM.

Runs INSIDE the isaac_ros_dev-aarch64 Docker container.

Usage:
  # Standalone nvblox (when VSLAM is already running)
  ros2 launch nvblox_mapping nvblox_bringup.launch.py

  # With custom topics
  ros2 launch nvblox_mapping nvblox_bringup.launch.py \
      depth_image:=/camera_front/depth/image_raw \
      depth_info:=/camera_front/depth/camera_info

  # Disable ESDF
  ros2 launch nvblox_mapping nvblox_bringup.launch.py enable_esdf:=false
"""
from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument, LogInfo
from launch.conditions import IfCondition
from launch.substitutions import LaunchConfiguration, PathJoinSubstitution
from launch_ros.actions import ComposableNodeContainer, LoadComposableNodes
from launch_ros.descriptions import ComposableNode
from launch_ros.substitutions import FindPackageShare


def generate_launch_description():
    # -- Topic remapping ------------------------------------------------------
    depth_image = LaunchConfiguration("depth_image")
    depth_info = LaunchConfiguration("depth_info")
    color_image = LaunchConfiguration("color_image")
    color_info = LaunchConfiguration("color_info")

    # -- Toggles --------------------------------------------------------------
    enable_esdf = LaunchConfiguration("enable_esdf")
    enable_color = LaunchConfiguration("enable_color")
    use_sim_time = LaunchConfiguration("use_sim_time")

    args = [
        DeclareLaunchArgument("depth_image",
                              default_value="/camera/depth/image_raw"),
        DeclareLaunchArgument("depth_info",
                              default_value="/camera/depth/camera_info"),
        DeclareLaunchArgument("color_image",
                              default_value="/camera/color/image_raw"),
        DeclareLaunchArgument("color_info",
                              default_value="/camera/color/camera_info"),
        DeclareLaunchArgument("enable_esdf", default_value="true"),
        DeclareLaunchArgument("enable_color", default_value="false"),
        DeclareLaunchArgument("use_sim_time", default_value="false"),
    ]

    # -- Config files ---------------------------------------------------------
    base_config = PathJoinSubstitution([
        FindPackageShare("nvblox_mapping"), "config", "nvblox_base.yaml"
    ])
    gemini_config = PathJoinSubstitution([
        FindPackageShare("nvblox_mapping"), "config", "nvblox_gemini335l.yaml"
    ])

    # -- Nvblox composable node -----------------------------------------------
    nvblox_node = ComposableNode(
        name="nvblox_node",
        package="nvblox_ros",
        plugin="nvblox::NvbloxNode",
        parameters=[base_config, gemini_config, {
            "use_color": False,
            "use_lidar": False,
            "use_sim_time": use_sim_time,
            "mapping_type": "static_tsdf",
        }],
        remappings=[
            ("camera_0/depth/image", depth_image),
            ("camera_0/depth/camera_info", depth_info),
            ("camera_0/color/image", color_image),
            ("camera_0/color/camera_info", color_info),
        ],
    )

    # -- Container ------------------------------------------------------------
    container = ComposableNodeContainer(
        name="nvblox_container",
        namespace="",
        package="rclcpp_components",
        executable="component_container_mt",
        composable_node_descriptions=[nvblox_node],
        parameters=[{"use_sim_time": use_sim_time}],
        output="screen",
        arguments=["--ros-args", "--log-level", "info"],
    )

    ld = LaunchDescription(args)
    ld.add_action(container)
    ld.add_action(LogInfo(msg=["[Nvblox] GPU 3D reconstruction started."]))
    ld.add_action(LogInfo(msg=["[Nvblox] Depth: ", depth_image,
                               " | Pose: /tf (VSLAM)"]))
    return ld
