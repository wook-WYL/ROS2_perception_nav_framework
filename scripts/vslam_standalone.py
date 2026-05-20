#!/usr/bin/env python3
"""
vslam_standalone.py — Launch Isaac ROS Visual SLAM without package dependencies.

This script runs INSIDE the isaac_ros_dev-aarch64 Docker container.
It directly creates the Visual SLAM composable node with Gemini 335L remapping.

Usage (inside Docker):
  python3 /workspaces/ros2_framework/scripts/vslam_standalone.py
  python3 /workspaces/ros2_framework/scripts/vslam_standalone.py --left /camera/left_ir/image_raw
"""
import argparse
import rclpy
from rclpy.node import Node
from rclpy.executors import MultiThreadedExecutor
from rclcpp_components.component_manager import ComponentManager


def main():
    parser = argparse.ArgumentParser(description="Isaac ROS Visual SLAM Launcher")
    parser.add_argument("--left", default="/camera/left_ir/image_raw")
    parser.add_argument("--left-info", default="/camera/left_ir/camera_info")
    parser.add_argument("--right", default="/camera/right_ir/image_raw")
    parser.add_argument("--right-info", default="/camera/right_ir/camera_info")
    parser.add_argument("--base-frame", default="camera_link")
    args = parser.parse_args()

    rclpy.init(args=[])
    node = rclpy.create_node("vslam_launcher")

    node.get_logger().info("Loading Isaac ROS Visual SLAM component...")

    # Load the Visual SLAM component into a component container
    # This uses the standard ROS2 component loading mechanism
    manager = ComponentManager()

    # Create the container first
    from launch_ros.actions import ComposableNodeContainer
    from launch_ros.descriptions import ComposableNode

    # We use a simpler approach: run via subprocess calling ros2 component
    import subprocess
    import os

    # Source the Isaac ROS environment
    env = os.environ.copy()
    env["AMENT_PREFIX_PATH"] = "/opt/ros/humble"

    # Build the component load command
    # First start a component container
    cmd_container = [
        "ros2", "run", "rclcpp_components", "component_container",
        "--ros-args",
        "-r", "__node:=visual_slam_launch_container",
    ]

    node.get_logger().info("Starting component container...")
    proc_container = subprocess.Popen(
        cmd_container,
        env=env,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
    )

    import time
    time.sleep(2)

    # Now load the Visual SLAM node into the container
    cmd_load = [
        "ros2", "component", "load",
        "/visual_slam_launch_container",
        "isaac_ros_visual_slam",
        "nvidia::isaac_ros::visual_slam::VisualSlamNode",
        "--node-name", "visual_slam_node",
        "-p", "rectified_images:=True",
        "-p", "enable_image_denoising:=False",
        "-p", "enable_imu_fusion:=False",
        "-p", "enable_slam_visualization:=True",
        "-p", "enable_landmarks_view:=True",
        "-p", "enable_observations_view:=True",
        "-p", "base_frame:=" + args.base_frame,
        "-p", "camera_optical_frames.0:=camera_left_ir_optical_frame",
        "-p", "camera_optical_frames.1:=camera_right_ir_optical_frame",
        "-p", "num_cameras:=2",
        "-p", "image_jitter_threshold_ms:=22.0",
        "-r", "visual_slam/image_0:=" + args.left,
        "-r", "visual_slam/camera_info_0:=" + args.left_info,
        "-r", "visual_slam/image_1:=" + args.right,
        "-r", "visual_slam/camera_info_1:=" + args.right_info,
    ]

    node.get_logger().info("Loading Visual SLAM node into container...")
    proc_load = subprocess.run(
        cmd_load,
        env=env,
        capture_output=True,
        text=True,
    )
    node.get_logger().info(f"Load result: {proc_load.stdout}")
    if proc_load.stderr:
        node.get_logger().error(f"Load error: {proc_load.stderr}")

    node.get_logger().info("Visual SLAM should be running. Checking topics...")
    time.sleep(3)

    # Verify topics
    proc_topics = subprocess.run(
        ["ros2", "topic", "list"],
        env=env,
        capture_output=True,
        text=True,
    )
    for line in proc_topics.stdout.split("\n"):
        if "visual_slam" in line.lower() or "odometry" in line.lower():
            node.get_logger().info(f"  Found: {line}")

    node.get_logger().info("Visual SLAM initialized. Keep container running...")
    try:
        while True:
            time.sleep(1)
            # Print container output periodically
            line = proc_container.stdout.readline()
            if line:
                print(line.decode().strip())
    except KeyboardInterrupt:
        node.get_logger().info("Shutting down...")
        proc_container.terminate()
        proc_container.wait()

    rclpy.shutdown()


if __name__ == "__main__":
    main()
