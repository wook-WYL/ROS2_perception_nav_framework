"""
imu_combiner.launch.py — Combine Gemini 335L accel + gyro into unified IMU topic.

The Orbbec Gemini 335L publishes:
  /camera/accel/sample  (sensor_msgs/Imu — linear_acceleration only)
  /camera/gyro/sample   (sensor_msgs/Imu — angular_velocity only)

Isaac ROS Visual SLAM expects:
  /visual_slam/imu      (sensor_msgs/Imu — both fields filled)

This composable node subscribes to both and publishes a combined message
on /visual_slam/imu. If only accel or only gyro arrive, it publishes the
partial message (best-effort fusion).

Usage:
  ros2 launch camera_driver imu_combiner.launch.py
  ros2 launch camera_driver imu_combiner.launch.py camera_name:=camera_front
"""
from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument
from launch.substitutions import LaunchConfiguration
from launch_ros.actions import ComposableNodeContainer
from launch_ros.descriptions import ComposableNode


def generate_launch_description():
    camera_name = LaunchConfiguration("camera_name")

    args = [
        DeclareLaunchArgument("camera_name", default_value="camera"),
    ]

    imu_combiner_node = ComposableNode(
        package="camera_driver",
        plugin="camera_driver::ImuCombinerNode",
        name="imu_combiner",
        namespace=camera_name,
        parameters=[{
            "accel_topic": "/accel/sample",
            "gyro_topic": "/gyro/sample",
            "imu_topic": "/imu",
            "max_interval_s": 0.01,
        }],
    )

    container = ComposableNodeContainer(
        name="imu_combiner_container",
        namespace="",
        package="rclcpp_components",
        executable="component_container",
        composable_node_descriptions=[imu_combiner_node],
        output="screen",
    )

    ld = LaunchDescription(args)
    ld.add_action(container)
    return ld
