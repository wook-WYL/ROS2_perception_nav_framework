#!/usr/bin/env python3
"""
System monitor node — publishes RobotStatus for Jetson health monitoring.
"""
import rclpy
from rclpy.node import Node
from robot_msgs.msg import RobotStatus
from std_msgs.msg import Header


class SystemMonitorNode(Node):
    def __init__(self):
        super().__init__("system_monitor")
        self.pub = self.create_publisher(RobotStatus, "/robot_status", 10)
        self.timer = self.create_timer(1.0, self.publish_status)
        self.get_logger().info("System monitor started")

    def publish_status(self):
        msg = RobotStatus()
        msg.header = Header(stamp=self.get_clock().now().to_msg(), frame_id="base_link")
        msg.state = RobotStatus.STATE_IDLE
        self.pub.publish(msg)


def main(args=None):
    rclpy.init(args=args)
    node = SystemMonitorNode()
    rclpy.spin(node)
    node.destroy_node()
    rclpy.shutdown()


if __name__ == "__main__":
    main()
