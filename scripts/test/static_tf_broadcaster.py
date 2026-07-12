#!/usr/bin/env python3
"""
static_tf_broadcaster.py — Publish static map→odom transform.

In Phase 1, we don't run Visual SLAM. This node publishes a static
identity transform from map to odom, simulating the case where the
robot's odometric frame coincides with the map origin.

TF tree:  map → odom (identity, static)

The odom→base_link transform is handled by fake_odom_publisher.py.
"""

import signal
import rclpy
from rclpy.node import Node
from geometry_msgs.msg import TransformStamped
from tf2_ros import StaticTransformBroadcaster


class StaticTfBroadcaster(Node):
    def __init__(self):
        super().__init__("static_tf_broadcaster")
        self.broadcaster = StaticTransformBroadcaster(self)
        self._publish_map_to_odom()
        self.get_logger().info("Published static TF: map → odom (identity)")

    def _publish_map_to_odom(self):
        t = TransformStamped()
        t.header.stamp = self.get_clock().now().to_msg()
        t.header.frame_id = "map"
        t.child_frame_id = "odom"
        t.transform.translation.x = 0.0
        t.transform.translation.y = 0.0
        t.transform.translation.z = 0.0
        t.transform.rotation.w = 1.0
        self.broadcaster.sendTransform(t)


def main():
    rclpy.init()
    node = StaticTfBroadcaster()

    # Graceful shutdown via SIGINT/SIGTERM (handles rclpy context race)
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
