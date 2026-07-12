"""
visual_slam_bringup.launch.py — Isaac ROS Visual SLAM.

Wraps the official isaac_ros_visual_slam with our parameter files.
Supports stereo VIO + loop closure + odometry output.
"""
from launch import LaunchDescription
from launch.actions import (
    DeclareLaunchArgument, LogInfo, OpaqueFunction
)
from launch.substitutions import LaunchConfiguration, PathJoinSubstitution
from launch_ros.actions import Node, ComposableNodeContainer
from launch_ros.descriptions import ComposableNode
from launch_ros.substitutions import FindPackageShare


def launch_setup(context, *args, **kwargs):
    use_sim_time = LaunchConfiguration("use_sim_time").perform(context)
    enable_loop_closure = LaunchConfiguration("enable_loop_closure").perform(context)
    image_topic_left = LaunchConfiguration("image_topic_left").perform(context)
    image_topic_right = LaunchConfiguration("image_topic_right").perform(context)
    imu_topic = LaunchConfiguration("imu_topic").perform(context)

    param_file = PathJoinSubstitution([
        FindPackageShare("visual_slam"), "config", "visual_slam_params.yaml"
    ])

    # == GPU-accelerated Visual SLAM node (NITROS enabled) ==
    vslam_node = ComposableNode(
        package="isaac_ros_visual_slam",
        plugin="nvidia::isaac_ros::visual_slam::VisualSlamNode",
        name="visual_slam_node",
        namespace="",
        parameters=[param_file, {
            "use_sim_time": use_sim_time == "true",
        }],
        remappings=[
            ("/visual_slam/image_0", image_topic_left),
            ("/visual_slam/image_1", image_topic_right),
            ("/visual_slam/camera_info_0", "/camera/left_ir/camera_info"),
            ("/visual_slam/camera_info_1", "/camera/right_ir/camera_info"),
            ("/visual_slam/imu", imu_topic),
            ("/tf", "/tf"),
        ],
    )

    container = ComposableNodeContainer(
        name="visual_slam_container",
        namespace="",
        package="rclcpp_components",
        executable="component_container_mt",
        composable_node_descriptions=[vslam_node],
        parameters=[{"use_sim_time": use_sim_time == "true"}],
        output="screen",
    )

    return [container]


def generate_launch_description() -> LaunchDescription:
    args = [
        DeclareLaunchArgument("use_sim_time", default_value="false"),
        DeclareLaunchArgument("enable_loop_closure", default_value="true"),
        DeclareLaunchArgument("image_topic_left",
                              default_value="/camera/left_ir/image_raw"),
        DeclareLaunchArgument("image_topic_right",
                              default_value="/camera/right_ir/image_raw"),
        DeclareLaunchArgument("imu_topic",
                              default_value="/camera/accel/sample"),
    ]

    ld = LaunchDescription(args)
    ld.add_action(OpaqueFunction(function=launch_setup))
    ld.add_action(LogInfo(msg=["[VisualSLAM] GPU-accelerated SLAM node launched."]))
    return ld
