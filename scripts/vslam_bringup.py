#!/usr/bin/env python3
"""
vslam_bringup.py — Launch Isaac ROS Visual SLAM directly using Python launch API.

This runs INSIDE the isaac_ros_dev-aarch64 Docker container.
It bypasses package-based launch and runs the launch description directly.

Usage (inside Docker, after source /opt/ros/humble/setup.bash):
  python3 /workspaces/ros2_framework/scripts/vslam_bringup.py
  python3 /workspaces/ros2_framework/scripts/vslam_bringup.py --left /camera/left_ir/image_raw
"""
import os
import sys
import argparse

# Ensure ROS2 humble is in the path
HUMBLE = "/opt/ros/humble"
if HUMBLE not in os.environ.get("AMENT_PREFIX_PATH", ""):
    os.environ["AMENT_PREFIX_PATH"] = HUMBLE
if HUMBLE not in os.environ.get("LD_LIBRARY_PATH", ""):
    os.environ["LD_LIBRARY_PATH"] = (os.environ.get("LD_LIBRARY_PATH", "") +
                                     ":" + HUMBLE + "/lib")

# Add Isaac ROS workspace lib to LD path
ISAAC_INSTALL = "/opt/ros/humble"
os.environ["LD_LIBRARY_PATH"] = (ISAAC_INSTALL + "/lib:" +
                                 os.environ.get("LD_LIBRARY_PATH", ""))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--left", default="/camera/left_ir/image_raw")
    parser.add_argument("--left-info", default="/camera/left_ir/camera_info")
    parser.add_argument("--right", default="/camera/right_ir/image_raw")
    parser.add_argument("--right-info", default="/camera/right_ir/camera_info")
    parser.add_argument("--base-frame", default="camera_link")
    parser.add_argument("--enable-imu", action="store_true")
    args = parser.parse_args()

    from launch import LaunchDescription, LaunchService
    from launch.actions import LogInfo
    from launch_ros.actions import ComposableNodeContainer
    from launch_ros.descriptions import ComposableNode

    visual_slam_node = ComposableNode(
        name="visual_slam_node",
        package="isaac_ros_visual_slam",
        plugin="nvidia::isaac_ros::visual_slam::VisualSlamNode",
        parameters=[{
            "enable_image_denoising": False,
            "rectified_images": True,
            "enable_imu_fusion": args.enable_imu,
            "enable_slam_visualization": True,
            "enable_landmarks_view": True,
            "enable_observations_view": True,
            "base_frame": args.base_frame,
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
            ("visual_slam/image_0", args.left),
            ("visual_slam/camera_info_0", args.left_info),
            ("visual_slam/image_1", args.right),
            ("visual_slam/camera_info_1", args.right_info),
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

    ld = LaunchDescription([
        LogInfo(msg=["[VSLAM] Starting Isaac ROS Visual SLAM for Gemini 335L"]),
        LogInfo(msg=["[VSLAM] Left:  ", args.left]),
        LogInfo(msg=["[VSLAM] Right: ", args.right]),
        LogInfo(msg=["[VSLAM] Base:  ", args.base_frame]),
        container,
    ])

    ls = LaunchService()
    ls.include_launch_description(ld)
    print("[VSLAM] Running...", flush=True)
    return ls.run()


if __name__ == "__main__":
    sys.exit(main())
