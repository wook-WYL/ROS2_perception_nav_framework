"""
nav2_bringup.launch.py — Complete Nav2 Navigation Stack Bringup.

Launches all Nav2 lifecycle nodes with our custom parameters.
Designed for Nvblox map + Visual SLAM odometry + depth camera obstacle detection.

Architecture:
  /nvblox_node/map_slice → costmap_bridge → /map → Global Costmap
  /camera/depth/points → Voxel Layer → Local Costmap
  /tf (map→odom→base_link) → Nav2 Transform Buffer

Usage:
  # Full Nav2 bringup
  ros2 launch navigation nav2_bringup.launch.py

  # With custom params
  ros2 launch navigation nav2_bringup.launch.py params_file:=/path/to/params.yaml
"""
import os
from launch import LaunchDescription
from launch.actions import (
    DeclareLaunchArgument, LogInfo
)
from launch.substitutions import LaunchConfiguration
from launch_ros.actions import Node


def generate_launch_description():
    # -- Arguments ------------------------------------------------------------
    params_file = LaunchConfiguration("params_file")
    use_sim_time = LaunchConfiguration("use_sim_time")
    autostart = LaunchConfiguration("autostart")
    map_topic = LaunchConfiguration("map_topic")
    odom_topic = LaunchConfiguration("odom_topic")
    namespace = LaunchConfiguration("namespace")

    # Default params file path — walks up from launch file to find workspace root
    _launch_file_dir = os.path.dirname(os.path.realpath(__file__))
    _ws_root = _launch_file_dir
    for _ in range(6):
        if os.path.isfile(os.path.join(_ws_root, "config", "nav2", "nav2_params.yaml")):
            break
        _ws_root = os.path.dirname(_ws_root)
    default_params = os.path.join(_ws_root, "config", "nav2", "nav2_params.yaml")

    args = [
        DeclareLaunchArgument("params_file", default_value=default_params,
                              description="Path to Nav2 params YAML"),
        DeclareLaunchArgument("use_sim_time", default_value="false"),
        DeclareLaunchArgument("autostart", default_value="true"),
        DeclareLaunchArgument("map_topic", default_value="/map",
                              description="Topic for global costmap static layer"),
        DeclareLaunchArgument("odom_topic", default_value="/visual_slam/tracking/odometry"),
        DeclareLaunchArgument("namespace", default_value="",
                              description="Robot namespace"),
    ]

    # -- Nav2 Lifecycle Nodes --------------------------------------------------
    # Remappings ensure Nav2 subscribes to our topic namespace
    remappings = [
        ("/tf", "/tf"),
        ("/tf_static", "/tf_static"),
        ("/map", map_topic),
        ("/odom", odom_topic),
    ]

    # Controller Server
    controller_server = Node(
        package="nav2_controller",
        executable="controller_server",
        name="controller_server",
        namespace=namespace,
        parameters=[params_file, {"use_sim_time": use_sim_time}],
        remappings=remappings,
        output="screen",
    )

    # Planner Server
    planner_server = Node(
        package="nav2_planner",
        executable="planner_server",
        name="planner_server",
        namespace=namespace,
        parameters=[params_file, {"use_sim_time": use_sim_time}],
        remappings=remappings,
        output="screen",
    )

    # Behavior Server (Recoveries)
    behavior_server = Node(
        package="nav2_behaviors",
        executable="behavior_server",
        name="behavior_server",
        namespace=namespace,
        parameters=[params_file, {"use_sim_time": use_sim_time}],
        remappings=remappings,
        output="screen",
    )

    # BT Navigator
    bt_navigator = Node(
        package="nav2_bt_navigator",
        executable="bt_navigator",
        name="bt_navigator",
        namespace=namespace,
        parameters=[params_file, {"use_sim_time": use_sim_time}],
        remappings=remappings,
        output="screen",
    )

    # Waypoint Follower
    waypoint_follower = Node(
        package="nav2_waypoint_follower",
        executable="waypoint_follower",
        name="waypoint_follower",
        namespace=namespace,
        parameters=[params_file, {"use_sim_time": use_sim_time}],
        remappings=remappings,
        output="screen",
    )

    # Velocity Smoother
    velocity_smoother = Node(
        package="nav2_velocity_smoother",
        executable="velocity_smoother",
        name="velocity_smoother",
        namespace=namespace,
        parameters=[params_file, {"use_sim_time": use_sim_time}],
        remappings=remappings,
        output="screen",
    )

    # Lifecycle Manager (auto-starts all nodes)
    lifecycle_manager = Node(
        package="nav2_lifecycle_manager",
        executable="lifecycle_manager",
        name="lifecycle_manager",
        namespace=namespace,
        parameters=[params_file, {
            "use_sim_time": use_sim_time,
            "autostart": autostart,
        }],
        output="screen",
    )

    ld = LaunchDescription(args)

    ld.add_action(LogInfo(msg=["[Nav2] Starting navigation stack..."]))
    ld.add_action(LogInfo(msg=["[Nav2] Params: ", params_file]))
    ld.add_action(LogInfo(msg=["[Nav2] Map topic: ", map_topic]))

    ld.add_action(controller_server)
    ld.add_action(planner_server)
    ld.add_action(behavior_server)
    ld.add_action(bt_navigator)
    ld.add_action(waypoint_follower)
    ld.add_action(velocity_smoother)
    ld.add_action(lifecycle_manager)

    ld.add_action(LogInfo(msg=["[Nav2] All nodes launched. Lifecycle auto-start enabled."]))
    return ld
