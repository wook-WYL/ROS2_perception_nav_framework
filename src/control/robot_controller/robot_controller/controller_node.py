#!/usr/bin/env python3
"""Robot motion controller — subscribes cmd_vel, converts to motor commands."""
import rclpy
from rclpy.node import Node
from geometry_msgs.msg import Twist
from nav_msgs.msg import Odometry


class RobotControllerNode(Node):
    def __init__(self):
        super().__init__("robot_controller")
        self.cmd_sub = self.create_subscription(Twist, "/cmd_vel", self.cmd_callback, 10)
        self.odom_sub = self.create_subscription(Odometry, "/odom", self.odom_callback, 10)
        self.get_logger().info("Robot controller ready")

    def cmd_callback(self, msg: Twist):
        # TODO: Convert Twist to motor PWM / CAN commands
        self.get_logger().debug(f"cmd_vel: v={msg.linear.x:.2f} w={msg.angular.z:.2f}")

    def odom_callback(self, msg: Odometry):
        pass  # Monitor odometry for safety checks


def main(args=None):
    rclpy.init(args=args)
    node = RobotControllerNode()
    rclpy.spin(node)
    node.destroy_node()
    rclpy.shutdown()


if __name__ == "__main__":
    main()
