"""
gemini_slam_bringup.launch.py — Host-side SLAM pipeline launcher.

Launches:
  1. Gemini 335L camera driver (stereo IR + IMU)
  2. Static TF: base_link → camera_link
  3. IMU combiner (accel + gyro → unified imu topic)

This runs ON THE HOST (Jetson Orin NX, no Docker).
Visual SLAM itself runs inside the isaac_ros_dev Docker container.

Usage:
  # Full stereo IR + IMU for VSLAM
  ros2 launch camera_driver gemini_slam_bringup.launch.py

  # With custom baseline calibration
  ros2 launch camera_driver gemini_slam_bringup.launch.py base_to_camera_x:=0.2

  # Minimal (no IMU)
  ros2 launch camera_driver gemini_slam_bringup.launch.py enable_imu:=false
"""
from launch import LaunchDescription
from launch.actions import (
    DeclareLaunchArgument, IncludeLaunchDescription, LogInfo
)
from launch.conditions import IfCondition
from launch.substitutions import LaunchConfiguration
from launch.launch_description_sources import PythonLaunchDescriptionSource
from launch_ros.actions import Node
from launch_ros.substitutions import FindPackageShare


def generate_launch_description():
    # -- Camera ----------------------------------------------------------------
    camera_name = LaunchConfiguration("camera_name")

    # -- Toggles ---------------------------------------------------------------
    enable_imu = LaunchConfiguration("enable_imu")

    # -- TF offsets ------------------------------------------------------------
    base_to_camera_x = LaunchConfiguration("base_to_camera_x")
    base_to_camera_y = LaunchConfiguration("base_to_camera_y")
    base_to_camera_z = LaunchConfiguration("base_to_camera_z")

    args = [
        DeclareLaunchArgument("camera_name", default_value="camera"),
        DeclareLaunchArgument("enable_imu", default_value="true"),
        DeclareLaunchArgument("base_to_camera_x", default_value="0.15"),
        DeclareLaunchArgument("base_to_camera_y", default_value="0.0"),
        DeclareLaunchArgument("base_to_camera_z", default_value="0.35"),
    ]

    # -- Camera driver (stereo IR optimized for VSLAM) -------------------------
    camera_launch = IncludeLaunchDescription(
        PythonLaunchDescriptionSource([
            FindPackageShare("camera_driver"),
            "/launch/sensors/camera.launch.py"
        ]),
        launch_arguments={
            "camera_name": camera_name,
            "enable_color": "false",        # VSLAM only needs IR
            "enable_depth": "false",        # Not needed for VSLAM
            "enable_left_ir": "true",
            "enable_right_ir": "true",
            "enable_point_cloud": "false",  # Save bandwidth
            "enable_colored_point_cloud": "false",
            "enable_imu": enable_imu,
            "publish_tf": "true",
            "enable_frame_sync": "true",
            "enable_noise_removal": "false",
        }.items(),
    )

    # -- Static TF: base_link → camera_link ------------------------------------
    camera_tf = Node(
        package="tf2_ros",
        executable="static_transform_publisher",
        name="camera_base_tf",
        arguments=[
            "--x", base_to_camera_x,
            "--y", base_to_camera_y,
            "--z", base_to_camera_z,
            "--roll", "0.0",
            "--pitch", "0.0",
            "--yaw", "0.0",
            "--frame-id", "base_link",
            "--child-frame-id", [
                camera_name, "_link"
            ],
        ],
        output="screen",
    )

    ld = LaunchDescription(args)
    ld.add_action(camera_launch)
    ld.add_action(camera_tf)
    ld.add_action(LogInfo(
        msg=["[SLAM Bringup] Camera pipeline started. ",
             "Ready for Isaac ROS Visual SLAM in Docker."])
    )
    return ld
