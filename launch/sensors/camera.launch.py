"""
camera.launch.py — Modular camera driver launch.

Launches Orbbec Gemini 335L stereo depth camera with standardized
topic naming, TF publishing, and Isaac ROS compatibility.

Supports single or multiple cameras via unique camera_name + serial.

Usage:
  # Default Gemini 335L
  ros2 launch camera_driver camera.launch.py

  # Custom camera name (namespace)
  ros2 launch camera_driver camera.launch.py camera_name:=camera_front

  # Specific serial number (multi-camera)
  ros2 launch camera_driver camera.launch.py serial_number:=CL5D51N0000

  # With visual SLAM optimized settings
  ros2 launch camera_driver camera.launch.py depth_preset:=HighAccuracy

  # Disable point cloud for SLAM-only
  ros2 launch camera_driver camera.launch.py enable_point_cloud:=false

Architecture:
  sensor_bringup.launch.py ──include──> camera.launch.py
                                         ├── Gemini335L (orbbec_camera)
                                         ├── TF: base_link → camera_link
                                         └── (future: multi-camera support)
"""
from launch import LaunchDescription
from launch.actions import (
    DeclareLaunchArgument, LogInfo, OpaqueFunction,
    GroupAction, RegisterEventHandler
)
from launch.conditions import IfCondition, UnlessCondition
from launch.event_handlers import OnProcessExit, OnProcessStart
from launch.substitutions import (
    LaunchConfiguration, PathJoinSubstitution, PythonExpression
)
from launch_ros.actions import Node, PushRosNamespace
from launch_ros.substitutions import FindPackageShare


def generate_launch_description() -> LaunchDescription:
    # -- Camera identity -------------------------------------------------------
    camera_name = LaunchConfiguration("camera_name")
    serial_number = LaunchConfiguration("serial_number")
    device_num = LaunchConfiguration("device_num")

    # -- Toggles ---------------------------------------------------------------
    enable_camera = LaunchConfiguration("enable_camera")
    enable_color = LaunchConfiguration("enable_color")
    enable_depth = LaunchConfiguration("enable_depth")
    enable_left_ir = LaunchConfiguration("enable_left_ir")
    enable_right_ir = LaunchConfiguration("enable_right_ir")
    enable_point_cloud = LaunchConfiguration("enable_point_cloud")
    enable_colored_point_cloud = LaunchConfiguration("enable_colored_point_cloud")
    enable_imu = LaunchConfiguration("enable_imu")
    enable_ldp = LaunchConfiguration("enable_ldp")
    depth_registration = LaunchConfiguration("depth_registration")

    # -- Quality ---------------------------------------------------------------
    color_qos = LaunchConfiguration("color_qos")
    depth_qos = LaunchConfiguration("depth_qos")
    color_format = LaunchConfiguration("color_format")
    depth_format = LaunchConfiguration("depth_format")

    # -- Depth config ----------------------------------------------------------
    depth_preset = LaunchConfiguration("depth_preset")
    align_mode = LaunchConfiguration("align_mode")
    enable_laser = LaunchConfiguration("enable_laser")
    laser_energy_level = LaunchConfiguration("laser_energy_level")

    # -- Filters ----------------------------------------------------------------
    enable_noise_removal = LaunchConfiguration("enable_noise_removal")
    noise_removal_min_diff = LaunchConfiguration("noise_removal_min_diff")
    noise_removal_max_size = LaunchConfiguration("noise_removal_max_size")
    enable_spatial_filter = LaunchConfiguration("enable_spatial_filter")
    enable_temporal_filter = LaunchConfiguration("enable_temporal_filter")
    enable_hole_filling = LaunchConfiguration("enable_hole_filling")

    # -- TF --------------------------------------------------------------------
    publish_tf = LaunchConfiguration("publish_tf")
    tf_publish_rate = LaunchConfiguration("tf_publish_rate")

    # -- Sync & time ------------------------------------------------------------
    enable_frame_sync = LaunchConfiguration("enable_frame_sync")
    time_domain = LaunchConfiguration("time_domain")

    # -- Misc ------------------------------------------------------------------
    use_sim_time = LaunchConfiguration("use_sim_time")
    uvc_backend = LaunchConfiguration("uvc_backend")
    log_level = LaunchConfiguration("log_level")
    config_file_path = LaunchConfiguration("config_file_path")

    args = [
        DeclareLaunchArgument("camera_name", default_value="camera"),
        DeclareLaunchArgument("serial_number", default_value=""),
        DeclareLaunchArgument("device_num", default_value="1"),

        DeclareLaunchArgument("enable_camera", default_value="true"),
        DeclareLaunchArgument("enable_color", default_value="false"),
        DeclareLaunchArgument("enable_depth", default_value="true"),
        DeclareLaunchArgument("enable_left_ir", default_value="true"),
        DeclareLaunchArgument("enable_right_ir", default_value="true"),
        DeclareLaunchArgument("enable_point_cloud", default_value="true"),
        DeclareLaunchArgument("enable_colored_point_cloud", default_value="false"),
        DeclareLaunchArgument("enable_imu", default_value="false"),
        DeclareLaunchArgument("enable_ldp", default_value="false"),
        DeclareLaunchArgument("depth_registration", default_value="false"),

        DeclareLaunchArgument("color_qos", default_value="SENSOR_DATA"),
        DeclareLaunchArgument("depth_qos", default_value="SENSOR_DATA"),
        DeclareLaunchArgument("color_format", default_value="ANY"),
        DeclareLaunchArgument("depth_format", default_value="ANY"),

        DeclareLaunchArgument("depth_preset", default_value="Default",
                              choices=["Default", "Hand", "HighAccuracy",
                                       "HighDensity", "MediumDensity"]),
        DeclareLaunchArgument("align_mode", default_value="HW",
                              choices=["HW", "SW"]),
        DeclareLaunchArgument("enable_laser", default_value="true"),
        DeclareLaunchArgument("laser_energy_level", default_value="-1"),

        DeclareLaunchArgument("enable_noise_removal", default_value="true"),
        DeclareLaunchArgument("noise_removal_min_diff", default_value="256"),
        DeclareLaunchArgument("noise_removal_max_size", default_value="80"),
        DeclareLaunchArgument("enable_spatial_filter", default_value="false"),
        DeclareLaunchArgument("enable_temporal_filter", default_value="false"),
        DeclareLaunchArgument("enable_hole_filling", default_value="false"),

        DeclareLaunchArgument("publish_tf", default_value="true"),
        DeclareLaunchArgument("tf_publish_rate", default_value="30.0"),

        DeclareLaunchArgument("enable_frame_sync", default_value="true"),
        DeclareLaunchArgument("time_domain", default_value="global"),

        DeclareLaunchArgument("use_sim_time", default_value="false"),
        DeclareLaunchArgument("uvc_backend", default_value="libuvc"),
        DeclareLaunchArgument("log_level", default_value="none"),
        DeclareLaunchArgument("config_file_path", default_value=""),
    ]

    # -- Gemini 335L camera node (orbbec_camera) -------------------------------
    # Uses the component_container for Humble compatibility
    gemini335l_node = GroupAction(
        condition=IfCondition(enable_camera),
        actions=[
            Node(
                package="orbbec_camera",
                executable="orbbec_camera_node",
                name="ob_camera_node",
                namespace=camera_name,
                parameters=[PathJoinSubstitution([
                    FindPackageShare("camera_driver"),
                    "config", "camera", "gemini335l_params.yaml"
                ]), {
                    "camera_name": camera_name,
                    "serial_number": serial_number,
                    "device_num": device_num,
                    "device_preset": depth_preset,
                    "enable_color": enable_color,
                    "enable_depth": enable_depth,
                    "enable_left_ir": enable_left_ir,
                    "enable_right_ir": enable_right_ir,
                    "enable_point_cloud": enable_point_cloud,
                    "enable_colored_point_cloud": enable_colored_point_cloud,
                    "enable_accel": enable_imu,
                    "enable_gyro": enable_imu,
                    "enable_ldp": enable_ldp,
                    "depth_registration": depth_registration,
                    "align_mode": align_mode,
                    "enable_laser": enable_laser,
                    "laser_energy_level": laser_energy_level,
                    "enable_noise_removal_filter": enable_noise_removal,
                    "noise_removal_filter_min_diff": noise_removal_min_diff,
                    "noise_removal_filter_max_size": noise_removal_max_size,
                    "enable_spatial_filter": enable_spatial_filter,
                    "enable_temporal_filter": enable_temporal_filter,
                    "enable_hole_filling_filter": enable_hole_filling,
                    "publish_tf": publish_tf,
                    "tf_publish_rate": tf_publish_rate,
                    "enable_frame_sync": enable_frame_sync,
                    "time_domain": time_domain,
                    "color_qos": color_qos,
                    "depth_qos": depth_qos,
                    "color_format": color_format,
                    "depth_format": depth_format,
                    "uvc_backend": uvc_backend,
                    "log_level": log_level,
                    "config_file_path": config_file_path,
                    "use_sim_time": use_sim_time,
                }],
                output="screen",
                emulate_tty=True,
            ),
        ],
    )

    # -- Static TF: base_link → camera_link ------------------------------------
    # Mount offset from robot_params.yaml: x=0.15, y=0.0, z=0.35
    camera_tf = Node(
        condition=IfCondition(enable_camera),
        package="tf2_ros",
        executable="static_transform_publisher",
        name="camera_base_tf",
        arguments=[
            "--x", "0.15",
            "--y", "0.0",
            "--z", "0.35",
            "--roll", "0.0",
            "--pitch", "0.0",
            "--yaw", "0.0",
            "--frame-id", "base_link",
            "--child-frame-id", "camera_link",
        ],
        output="screen",
    )

    ld = LaunchDescription(args)
    ld.add_action(gemini335l_node)
    ld.add_action(camera_tf)
    ld.add_action(LogInfo(msg=["[Camera] Gemini 335L camera module launched."]))
    return ld
