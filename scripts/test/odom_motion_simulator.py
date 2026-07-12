#!/usr/bin/env python3
"""
odom_motion_simulator.py — Differential-drive odometry simulator for Phase 2.

Subscribes to /cmd_vel and integrates velocity commands over time to
compute the robot's pose in the odom frame. Publishes:
  1. nav_msgs/Odometry on /visual_slam/tracking/odometry
  2. TF transform odom → base_link

Phase 1 was stationary (all velocities zero).
Phase 2 simulates actual robot motion driven by Nav2's controller.

Usage:
  python3 scripts/test/odom_motion_simulator.py
"""

import math
import signal
import rclpy
from rclpy.node import Node
from geometry_msgs.msg import Twist, TransformStamped
from nav_msgs.msg import Odometry
from tf2_ros import TransformBroadcaster


class OdomMotionSimulator(Node):
    def __init__(self):
        super().__init__("odom_motion_simulator")

        # Robot pose in odom frame: [x, y, yaw]
        self.x = 0.0
        self.y = 0.0
        self.yaw = 0.0

        # Timestamp of last cmd_vel for dt calculation (None = first msg)
        self.last_cmd_time = None

        # Subscribers / Publishers
        self.cmd_sub = self.create_subscription(
            Twist, "/cmd_vel", self._cmd_vel_callback, 10
        )
        self.odom_pub = self.create_publisher(
            Odometry, "/visual_slam/tracking/odometry", 10
        )
        self.tf_broadcaster = TransformBroadcaster(self)

        # Publish odometry + TF at 20 Hz
        self.timer = self.create_timer(0.05, self._publish)

        self.get_logger().info(
            "Odom motion simulator ready (differential drive)"
        )
        self.get_logger().info(
            "Subscribing /cmd_vel → odom on /visual_slam/tracking/odometry"
        )

    def _cmd_vel_callback(self, msg: Twist):
        """Integrate velocity command to update robot pose."""
        now = self.get_clock().now()
        if self.last_cmd_time is None:
            # First message — just record timestamp, don't integrate yet
            self.last_cmd_time = now
            return
        dt = (now - self.last_cmd_time).nanoseconds * 1e-9
        self.last_cmd_time = now

        # Clamp dt to avoid unrealistic jumps after pause
        if dt > 0.5 or dt <= 0.0:
            return

        vx = msg.linear.x
        wz = msg.angular.z

        # Differential-drive kinematics (simple Euler integration)
        if abs(wz) < 1e-6:
            # Straight line
            self.x += vx * dt * math.cos(self.yaw)
            self.y += vx * dt * math.sin(self.yaw)
        else:
            # Arc motion (ICC at distance R = vx/wz)
            radius = vx / wz
            self.x += radius * (math.sin(self.yaw + wz * dt) - math.sin(self.yaw))
            self.y -= radius * (math.cos(self.yaw + wz * dt) - math.cos(self.yaw))
            self.yaw += wz * dt

    def _publish(self):
        """Publish odometry message + TF at timer rate."""
        now = self.get_clock().now().to_msg()
        cy = math.cos(self.yaw * 0.5)
        sy = math.sin(self.yaw * 0.5)

        # Odometry
        odom = Odometry()
        odom.header.stamp = now
        odom.header.frame_id = "odom"
        odom.child_frame_id = "base_link"
        odom.pose.pose.position.x = self.x
        odom.pose.pose.position.y = self.y
        odom.pose.pose.position.z = 0.0
        odom.pose.pose.orientation.z = sy
        odom.pose.pose.orientation.w = cy
        odom.twist.twist.linear.x = 0.0   # current velocity (unknown outside callback)
        odom.twist.twist.angular.z = 0.0
        self.odom_pub.publish(odom)

        # TF: odom → base_link
        t = TransformStamped()
        t.header.stamp = now
        t.header.frame_id = "odom"
        t.child_frame_id = "base_link"
        t.transform.translation.x = self.x
        t.transform.translation.y = self.y
        t.transform.translation.z = 0.0
        t.transform.rotation.z = sy
        t.transform.rotation.w = cy
        self.tf_broadcaster.sendTransform(t)


def main():
    rclpy.init()
    node = OdomMotionSimulator()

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
