"""
sensors_bringup.launch.py — Sensor Driver Module.

Launches all configured sensor drivers.
Each sensor can be toggled independently.

Supported: Orbbec Gemini 335L, RealSense D435/D455, IMU, LiDAR (future).
"""
from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument, LogInfo, OpaqueFunction, TimerAction
from launch.conditions import IfCondition
from launch.substitutions import LaunchConfiguration, PathJoinSubstitution
from launch_ros.actions import Node
from launch_ros.substitutions import FindPackageShare


def generate_launch_description() -> LaunchDescription:
    # -- Toggles per-sensor ---------------------------------------------------
    enable_orbbec = LaunchConfiguration("enable_orbbec")
    enable_realsense = LaunchConfiguration("enable_realsense")
    enable_imu_ext = LaunchConfiguration("enable_imu_ext")
    enable_lidar = LaunchConfiguration("enable_lidar")
    use_sim_time = LaunchConfiguration("use_sim_time")

    args = [
        DeclareLaunchArgument("enable_orbbec", default_value="true",
                              description="Enable Orbbec Gemini 335L camera"),
        DeclareLaunchArgument("enable_realsense", default_value="false",
                              description="Enable RealSense D435/D455 camera"),
        DeclareLaunchArgument("enable_imu_ext", default_value="false",
                              description="Enable external IMU"),
        DeclareLaunchArgument("enable_lidar", default_value="false",
                              description="Enable LiDAR (future)"),
        DeclareLaunchArgument("use_sim_time", default_value="false"),
        DeclareLaunchArgument("orbbec_serial", default_value="",
                              description="Orbbec camera serial number"),
        DeclareLaunchArgument("orbbec_depth_preset", default_value="Default",
                              choices=["Default", "Hand", "HighAccuracy",
                                       "HighDensity", "MediumDensity"]),
        DeclareLaunchArgument("realsense_serial", default_value=""),
    ]

    # ==========================================================================
    # Orbbec Gemini 335L — Primary research camera (stereo depth + RGB + IMU)
    # ==========================================================================
    orbbec_node = Node(
        condition=IfCondition(enable_orbbec),
        package="orbbec_camera",
        executable="orbbec_camera_node",
        name="ob_camera_node",
        namespace="camera",
        parameters=[PathJoinSubstitution([
            FindPackageShare("camera_driver"),
            "config", "camera", "gemini335l_params.yaml"
        ]), {
            "use_sim_time": use_sim_time,
            "serial_number": LaunchConfiguration("orbbec_serial"),
            "device_preset": LaunchConfiguration("orbbec_depth_preset"),
        }],
        output="screen",
        emulate_tty=True,
    )

    # -- Static TF: base_link → camera_link (Gemini 335L mount offset) ---------
    orbbec_tf = Node(
        condition=IfCondition(enable_orbbec),
        package="tf2_ros",
        executable="static_transform_publisher",
        name="camera_base_tf",
        arguments=["--x", "0.15", "--y", "0.0", "--z", "0.35",
                   "--roll", "0.0", "--pitch", "0.0", "--yaw", "0.0",
                   "--frame-id", "base_link",
                   "--child-frame-id", "camera_link"],
        output="screen",
    )

    # ==========================================================================
    # RealSense D435/D455 — Secondary / fallback camera
    # ==========================================================================
    realsense_node = Node(
        condition=IfCondition(enable_realsense),
        package="realsense2_camera",
        executable="realsense2_camera_node",
        name="realsense_camera",
        namespace="camera",
        parameters=[PathJoinSubstitution([
            FindPackageShare("camera_driver"), "config", "realsense_params.yaml"
        ]), {
            "use_sim_time": use_sim_time,
        }],
        output="screen",
    )

    realsense_tf = Node(
        condition=IfCondition(enable_realsense),
        package="tf2_ros",
        executable="static_transform_publisher",
        name="realsense_camera_base_tf",
        arguments=["0.1", "0", "0.15", "0", "0", "0", "1",
                   "base_link", "camera_link"],
    )

    # ==========================================================================
    # External IMU (if standalone IMU mounted)
    # ==========================================================================
    imu_tf = Node(
        condition=IfCondition(enable_imu_ext),
        package="tf2_ros",
        executable="static_transform_publisher",
        name="imu_ext_tf",
        arguments=["0", "0", "0.1", "0", "0", "0", "1",
                   "camera_link", "imu_link"],
    )

    ld = LaunchDescription(args)
    ld.add_action(orbbec_node)
    ld.add_action(orbbec_tf)
    ld.add_action(realsense_node)
    ld.add_action(realsense_tf)
    ld.add_action(imu_tf)
    ld.add_action(LogInfo(msg=["[Sensors] Driver module launched."]))
    return ld
