"""
mapping_pipeline.launch.py — Complete Spatial Mapping Pipeline.

Launches:
  1. Isaac ROS Visual SLAM (stereo VIO → odom + TF)
  2. Nvblox (depth + pose → TSDF/ESDF/Occupancy)

This runs INSIDE the isaac_ros_dev-aarch64 Docker container.
The camera driver runs ON THE HOST (Jetson Orin NX).

Data flow:
  Gemini 335L (Host)
    ├── IR stereo → Visual SLAM → /tf (map→odom→base_link)
    └── Depth    → Nvblox → /nvblox/tsdf_layer
                             /nvblox/esdf_slice
                             /nvblox/occupancy_slice
                             /nvblox/mesh

Usage (inside Docker):
  ros2 launch mapping mapping_pipeline.launch.py
  ros2 launch mapping mapping_pipeline.launch.py enable_esdf:=false
  ros2 launch mapping mapping_pipeline.launch.py enable_color:=true
"""
from launch import LaunchDescription
from launch.actions import (
    DeclareLaunchArgument, LogInfo, TimerAction
)
from launch.conditions import IfCondition
from launch.substitutions import LaunchConfiguration, PathJoinSubstitution
from launch_ros.actions import ComposableNodeContainer
from launch_ros.descriptions import ComposableNode
from launch_ros.substitutions import FindPackageShare


def generate_launch_description():
    # -- Camera topics --------------------------------------------------------
    left_image = LaunchConfiguration("left_image")
    left_info = LaunchConfiguration("left_info")
    right_image = LaunchConfiguration("right_image")
    right_info = LaunchConfiguration("right_info")
    depth_image = LaunchConfiguration("depth_image")
    depth_info = LaunchConfiguration("depth_info")

    # -- Toggles --------------------------------------------------------------
    enable_esdf = LaunchConfiguration("enable_esdf")
    enable_color = LaunchConfiguration("enable_color")
    enable_imu = LaunchConfiguration("enable_imu")
    use_sim_time = LaunchConfiguration("use_sim_time")

    args = [
        DeclareLaunchArgument("left_image",
                              default_value="/camera/left_ir/image_raw"),
        DeclareLaunchArgument("left_info",
                              default_value="/camera/left_ir/camera_info"),
        DeclareLaunchArgument("right_image",
                              default_value="/camera/right_ir/image_raw"),
        DeclareLaunchArgument("right_info",
                              default_value="/camera/right_ir/camera_info"),
        DeclareLaunchArgument("depth_image",
                              default_value="/camera/depth/image_raw"),
        DeclareLaunchArgument("depth_info",
                              default_value="/camera/depth/camera_info"),
        DeclareLaunchArgument("enable_esdf", default_value="true"),
        DeclareLaunchArgument("enable_color", default_value="false"),
        DeclareLaunchArgument("enable_imu", default_value="false"),
        DeclareLaunchArgument("use_sim_time", default_value="false"),
    ]

    # -- Config paths ---------------------------------------------------------
    vslam_params = PathJoinSubstitution([
        FindPackageShare("visual_slam"), "config", "visual_slam_params.yaml"
    ])
    nvblox_base = PathJoinSubstitution([
        FindPackageShare("nvblox_mapping"), "config", "nvblox_base.yaml"
    ])
    nvblox_gemini = PathJoinSubstitution([
        FindPackageShare("nvblox_mapping"), "config", "nvblox_gemini335l.yaml"
    ])

    # ==========================================================================
    # Visual SLAM Node (stereo VIO)
    # ==========================================================================
    vslam_node = ComposableNode(
        package="isaac_ros_visual_slam",
        plugin="nvidia::isaac_ros::visual_slam::VisualSlamNode",
        name="visual_slam_node",
        parameters=[vslam_params, {
            "use_sim_time": use_sim_time,
            "enable_imu_fusion": enable_imu,
            "num_cameras": 2,
            "base_frame": "base_link",
            "map_frame": "map",
            "odom_frame": "odom",
            "camera_optical_frames": [
                "camera_left_ir_optical_frame",
                "camera_right_ir_optical_frame",
            ],
            "rectified_images": True,
            "enable_image_denoising": False,
            "enable_slam_visualization": True,
            "enable_landmarks_view": True,
            "enable_observations_view": True,
            "enable_localization_n_mapping": False,
            "image_jitter_threshold_ms": 35.0,
        }],
        remappings=[
            ("visual_slam/image_0", left_image),
            ("visual_slam/camera_info_0", left_info),
            ("visual_slam/image_1", right_image),
            ("visual_slam/camera_info_1", right_info),
        ],
    )

    # ==========================================================================
    # Nvblox Node (TSDF/ESDF reconstruction)
    # ==========================================================================
    nvblox_node = ComposableNode(
        name="nvblox_node",
        package="nvblox_ros",
        plugin="nvblox::NvbloxNode",
        parameters=[nvblox_base, nvblox_gemini, {
            "use_color": False,
            "use_lidar": False,
            "use_sim_time": use_sim_time,
        }],
        remappings=[
            ("camera_0/depth/image", depth_image),
            ("camera_0/depth/camera_info", depth_info),
        ],
    )

    # ==========================================================================
    # Shared Component Container (both nodes run in same process = shared GPU)
    # ==========================================================================
    container = ComposableNodeContainer(
        name="mapping_pipeline_container",
        namespace="",
        package="rclcpp_components",
        executable="component_container_mt",
        composable_node_descriptions=[vslam_node, nvblox_node],
        parameters=[{"use_sim_time": use_sim_time}],
        output="screen",
        arguments=["--ros-args", "--log-level", "info"],
    )

    ld = LaunchDescription(args)
    ld.add_action(container)
    ld.add_action(LogInfo(msg=["[Mapping Pipeline] Visual SLAM + Nvblox started."]))
    ld.add_action(LogInfo(msg=["[Mapping Pipeline] IR: ", left_image,
                               " + ", right_image]))
    ld.add_action(LogInfo(msg=["[Mapping Pipeline] Depth: ", depth_image]))
    ld.add_action(LogInfo(msg=["[Mapping Pipeline] Output: /tf + "
                               "/nvblox/tsdf_layer + /nvblox/esdf_slice"]))
    return ld
