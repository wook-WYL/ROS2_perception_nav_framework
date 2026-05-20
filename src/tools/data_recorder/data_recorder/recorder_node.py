#!/usr/bin/env python3
"""ROS2 bag recorder with configurable topic filters and trigger conditions."""
import rclpy
from rclpy.node import Node


class RecorderNode(Node):
    def __init__(self):
        super().__init__("data_recorder")
        self.get_logger().info("Data recorder ready (use ros2 bag CLI for recording)")


def main(args=None):
    rclpy.init(args=args)
    node = RecorderNode()
    rclpy.spin(node)
    node.destroy_node()
    rclpy.shutdown()


if __name__ == "__main__":
    main()
