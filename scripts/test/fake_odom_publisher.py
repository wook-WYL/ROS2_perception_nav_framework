#!/usr/bin/env python3
"""
fake_odom_publisher.py — Publish simulated odometry for Nav2 testing.

Publishes:
  1. nav_msgs/Odometry on /visual_slam/tracking/odometry
     (matching the odom_topic expected by Nav2 in nav2_params.yaml)
  2. TF transform odom → base_link (computed from the odometry pose)

Phase 1: Robot is stationary at origin (all velocities zero).
Phase 2: Simple velocity commands can be injected for motion simulation.
"""

import signal
import rclpy
from rclpy.node import Node
from geometry_msgs.msg import TransformStamped
from nav_msgs.msg import Odometry
from tf2_ros import TransformBroadcaster


class FakeOdomPublisher(Node):
    def __init__(self):
        super().__init__("fake_odom_publisher")
        self.tf_broadcaster = TransformBroadcaster(self)
        self.odom_pub = self.create_publisher(Odometry, "/visual_slam/tracking/odometry", 10)
        self.timer = self.create_timer(0.05, self._publish)  # 20 Hz
        self.get_logger().info("Publishing fake odometry on /visual_slam/tracking/odometry @ 20 Hz")

    def _publish(self):
        now = self.get_clock().now().to_msg()

        # -- Odometry message --------------------------------------------------
        odom = Odometry()
        odom.header.stamp = now
        odom.header.frame_id = "odom"
        odom.child_frame_id = "base_link"
        odom.pose.pose.position.x = 0.0
        odom.pose.pose.position.y = 0.0
        odom.pose.pose.position.z = 0.0
        odom.pose.pose.orientation.w = 1.0
        odom.twist.twist.linear.x = 0.0
        odom.twist.twist.angular.z = 0.0
        self.odom_pub.publish(odom)

        # -- TF: odom → base_link ----------------------------------------------
        t = TransformStamped()
        t.header.stamp = now
        t.header.frame_id = "odom"
        t.child_frame_id = "base_link"
        t.transform.translation.x = odom.pose.pose.position.x
        t.transform.translation.y = odom.pose.pose.position.y
        t.transform.translation.z = odom.pose.pose.position.z
        t.transform.rotation = odom.pose.pose.orientation
        self.tf_broadcaster.sendTransform(t)


def main():
    rclpy.init()
    node = FakeOdomPublisher()

    def _shutdown(signum, frame):
        node.destroy_node()
        try:
            rclpy.shutdown()
        except Exception:
            pass
        raise SystemExit(0)

    signal.signal(signal.SIGINT, _shutdown)
    signal.signal(signal.SIGTERM, _shutdown)

    try:
        rclpy.spin(node)
    except (KeyboardInterrupt, SystemExit):
        pass


if __name__ == "__main__":
    main()
