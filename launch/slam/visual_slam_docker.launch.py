"""
visual_slam_docker.launch.py — Isaac ROS Visual SLAM for Gemini 335L.

Runs INSIDE the isaac_ros_dev-aarch64 Docker container.
Maps Gemini 335L stereo IR topics to Isaac ROS Visual SLAM inputs.

Default topic mapping:
  /camera/left_ir/image_raw   → /visual_slam/image_0
  /camera/left_ir/camera_info → /visual_slam/camera_info_0
  /camera/right_ir/image_raw  → /visual_slam/image_1
  /camera/right_ir/camera_info→ /visual_slam/camera_info_1

Override via launch args:
  ros2 launch camera_driver visual_slam_docker.launch.py \
      left_image:=/my_camera/left_ir/image_raw \
      left_info:=/my_camera/left_ir/camera_info
"""
from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument, LogInfo
from launch.substitutions import LaunchConfiguration
from launch_ros.actions import ComposableNodeContainer
from launch_ros.descriptions import ComposableNode


def generate_launch_description():
    left_image = LaunchConfiguration("left_image")
    left_info = LaunchConfiguration("left_info")
    right_image = LaunchConfiguration("right_image")
    right_info = LaunchConfiguration("right_info")
    enable_imu = LaunchConfiguration("enable_imu")
    base_frame = LaunchConfiguration("base_frame")

    args = [
        DeclareLaunchArgument("left_image",
                              default_value="/camera/left_ir/image_raw"),
        DeclareLaunchArgument("left_info",
                              default_value="/camera/left_ir/camera_info"),
        DeclareLaunchArgument("right_image",
                              default_value="/camera/right_ir/image_raw"),
        DeclareLaunchArgument("right_info",
                              default_value="/camera/right_ir/camera_info"),
        DeclareLaunchArgument("enable_imu", default_value="false"),
        DeclareLaunchArgument("base_frame", default_value="camera_link"),
    ]

    visual_slam_node = ComposableNode(
        name="visual_slam_node",
        package="isaac_ros_visual_slam",
        plugin="nvidia::isaac_ros::visual_slam::VisualSlamNode",
        parameters=[{
            "enable_image_denoising": False,
            "rectified_images": True,
            "enable_imu_fusion": False,
            "enable_slam_visualization": True,
            "enable_landmarks_view": True,
            "enable_observations_view": True,
            "base_frame": base_frame,
            "camera_optical_frames": [
                "camera_left_ir_optical_frame",
                "camera_right_ir_optical_frame",
            ],
            "num_cameras": 2,
            "image_jitter_threshold_ms": 22.0,
            "enable_localization_n_mapping": False,
            "gyro_noise_density": 0.000244,
            "gyro_random_walk": 0.000019393,
            "accel_noise_density": 0.001862,
            "accel_random_walk": 0.003,
            "calibration_frequency": 200.0,
            "imu_frame": "camera_gyro_optical_frame",
        }],
        remappings=[
            ("visual_slam/image_0", left_image),
            ("visual_slam/camera_info_0", left_info),
            ("visual_slam/image_1", right_image),
            ("visual_slam/camera_info_1", right_info),
        ],
    )

    container = ComposableNodeContainer(
        name="visual_slam_launch_container",
        namespace="",
        package="rclcpp_components",
        executable="component_container",
        composable_node_descriptions=[visual_slam_node],
        output="screen",
    )

    ld = LaunchDescription(args)
    ld.add_action(LogInfo(
        msg=["[VSLAM Docker] Left: ", left_image, " | Right: ", right_image,
             " | Base: ", base_frame]
    ))
    ld.add_action(container)
    return ld
