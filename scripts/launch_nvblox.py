#!/usr/bin/env python3
"""
launch_nvblox.py — Self-contained Nvblox launcher for Docker.

Does NOT depend on ament_index or package discovery.
Uses paths relative to the workspace mount point.

Usage (inside Docker):
  python3 /workspaces/ros2_framework/scripts/launch_nvblox.py
  python3 /workspaces/ros2_framework/scripts/launch_nvblox.py --depth /camera/depth/image_raw
  python3 /workspaces/ros2_framework/scripts/launch_nvblox.py --with-vslam
"""
import os
import sys
import argparse

# Workspace root inside Docker
WS_ROOT = "/workspaces/ros2_framework"

# Config paths
NVBLOX_BASE = os.path.join(WS_ROOT, "config/nvblox/nvblox_base.yaml")
NVBLOX_GEMINI = os.path.join(WS_ROOT, "config/nvblox/nvblox_gemini335l.yaml")
VSLAM_PARAMS = os.path.join(WS_ROOT, "config/slam/visual_slam_params.yaml")


def main():
    parser = argparse.ArgumentParser(description="Launch Nvblox with optional VSLAM")
    parser.add_argument("--depth", default="/camera/depth/image_raw")
    parser.add_argument("--depth-info", default="/camera/depth/camera_info")
    parser.add_argument("--color", default="/camera/color/image_raw")
    parser.add_argument("--color-info", default="/camera/color/camera_info")
    parser.add_argument("--left-ir", default="/camera/left_ir/image_raw")
    parser.add_argument("--left-ir-info", default="/camera/left_ir/camera_info")
    parser.add_argument("--right-ir", default="/camera/right_ir/image_raw")
    parser.add_argument("--right-ir-info", default="/camera/right_ir/camera_info")
    parser.add_argument("--with-vslam", action="store_true",
                        help="Also launch Visual SLAM in the same container")
    parser.add_argument("--voxel-size", type=float, default=0.05)
    parser.add_argument("--esdf", action="store_true", default=True)
    parser.add_argument("--debug", action="store_true")
    parser.add_argument("--use-sim-time", action="store_true")
    args = parser.parse_args()

    from launch import LaunchDescription, LaunchService
    from launch.actions import LogInfo
    from launch_ros.actions import ComposableNodeContainer
    from launch_ros.descriptions import ComposableNode

    composable_nodes = []

    # -- Visual SLAM (optional) -----------------------------------------------
    if args.with_vslam:
        vslam_node = ComposableNode(
            package="isaac_ros_visual_slam",
            plugin="nvidia::isaac_ros::visual_slam::VisualSlamNode",
            name="visual_slam_node",
            parameters=[VSLAM_PARAMS, {
                "num_cameras": 2,
                "base_frame": "base_link",
                "map_frame": "map",
                "odom_frame": "odom",
                "rectified_images": True,
                "enable_image_denoising": False,
                "enable_slam_visualization": True,
                "enable_landmarks_view": True,
                "enable_observations_view": True,
                "enable_localization_n_mapping": False,
                "image_jitter_threshold_ms": 70.0,
                "camera_optical_frames": [
                    "camera_left_ir_optical_frame",
                    "camera_right_ir_optical_frame",
                ],
                "enable_imu_fusion": False,
                "use_sim_time": args.use_sim_time,
            }],
            remappings=[
                ("visual_slam/image_0", args.left_ir),
                ("visual_slam/camera_info_0", args.left_ir_info),
                ("visual_slam/image_1", args.right_ir),
                ("visual_slam/camera_info_1", args.right_ir_info),
            ],
        )
        composable_nodes.append(vslam_node)

    # -- Nvblox ---------------------------------------------------------------
    nvblox_params = {
        "global_frame": "map",
        "robot_frame": "base_link",
        "map_clearing_frame_id": "camera_link",
        "use_tf_transforms": True,
        "use_depth": True,
        "use_color": False,
        "use_lidar": False,
        "mapping_type": "static_tsdf",
        "voxel_size": args.voxel_size,
        "esdf_mode": "2d",
        "publish_esdf_distance_slice": True,
        "integrate_depth_rate_hz": 30.0,
        "update_mesh_rate_hz": 5.0,
        "update_esdf_rate_hz": 10.0,
        "publish_layer_rate_hz": 5.0,
        "map_clearing_radius_m": -1.0,
        "max_back_projection_distance": 5.0,
        "input_qos": "SENSOR_DATA",
        "cuda_stream_type": 1,
        "use_sim_time": args.use_sim_time,
        # Static mapper
        "static_mapper": {
            "projective_integrator_max_integration_distance_m": 5.0,
            "projective_integrator_truncation_distance_vox": 4.0,
            "projective_integrator_max_weight": 5.0,
            "esdf_slice_height": 0.0,
            "esdf_slice_min_height": -0.1,
            "esdf_slice_max_height": 0.3,
            "mesh_integrator_min_weight": 0.1,
            "free_region_occupancy_probability": 0.45,
            "occupied_region_occupancy_probability": 0.55,
        },
    }

    if args.debug:
        nvblox_params.update({
            "print_rates_to_console": True,
            "print_timings_to_console": True,
            "print_delays_to_console": True,
            "print_queue_drops_to_console": True,
            "print_statistics_on_console_period_ms": 5000,
        })

    nvblox_node = ComposableNode(
        package="nvblox_ros",
        plugin="nvblox::NvbloxNode",
        name="nvblox_node",
        parameters=[nvblox_params],
        remappings=[
            ("camera_0/depth/image", args.depth),
            ("camera_0/depth/camera_info", args.depth_info),
            ("camera_0/color/image", args.color),
            ("camera_0/color/camera_info", args.color_info),
        ],
    )
    composable_nodes.append(nvblox_node)

    # -- Container ------------------------------------------------------------
    container_name = "mapping_pipeline_container" if args.with_vslam else "nvblox_container"

    container = ComposableNodeContainer(
        name=container_name,
        namespace="",
        package="rclcpp_components",
        executable="component_container_mt",
        composable_node_descriptions=composable_nodes,
        output="screen",
        arguments=["--ros-args", "--log-level", "info"],
    )

    ld = LaunchDescription([
        LogInfo(msg=[f"[Launch] Nvblox {'+ VSLAM ' if args.with_vslam else ''}"
                     f"startup..."]),
        LogInfo(msg=[f"[Launch] Depth: {args.depth}"]),
        LogInfo(msg=[f"[Launch] Pose: /tf (VSLAM)"]),
        container,
    ])

    ls = LaunchService()
    ls.include_launch_description(ld)
    print(f"[Launch] Running Nvblox {'+ VSLAM' if args.with_vslam else ''}...", flush=True)
    return ls.run()


if __name__ == "__main__":
    sys.exit(main())
