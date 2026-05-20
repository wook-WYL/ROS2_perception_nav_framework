#!/usr/bin/env python3
"""Converts depth image to simulated laser scan for Nav2 local obstacle avoidance.

Without a physical LiDAR, this provides /scan to Nav2's obstacle layer
by taking a horizontal slice through the depth image.

Use this when:
- Robot has no LiDAR
- Depth camera pointcloud is too dense for real-time costmap updates
- Need a lightweight alternative to pointcloud-based obstacle detection
"""
import rclpy
from rclpy.node import Node
from rclpy.qos import QoSProfile, ReliabilityPolicy, DurabilityPolicy
from sensor_msgs.msg import Image, LaserScan, CameraInfo
import numpy as np
import math


class DepthToScan(Node):
    def __init__(self):
        super().__init__("depth_to_scan")

        self.declare_parameter("depth_topic", "/camera/depth/image_raw")
        self.declare_parameter("depth_info_topic", "/camera/depth/camera_info")
        self.declare_parameter("scan_topic", "/scan")
        self.declare_parameter("scan_frame", "camera_depth_optical_frame")
        self.declare_parameter("range_min", 0.2)
        self.declare_parameter("range_max", 5.0)
        self.declare_parameter("scan_height", 5)
        self.declare_parameter("angle_min", -math.pi / 3)
        self.declare_parameter("angle_max", math.pi / 3)
        self.declare_parameter("angle_increment", 0.01)
        self.declare_parameter("publish_rate", 10.0)

        depth_topic = self.get_parameter("depth_topic").value
        depth_info_topic = self.get_parameter("depth_info_topic").value
        scan_topic = self.get_parameter("scan_topic").value
        self.scan_frame = self.get_parameter("scan_frame").value
        self.range_min = self.get_parameter("range_min").value
        self.range_max = self.get_parameter("range_max").value
        self.scan_height = self.get_parameter("scan_height").value
        self.angle_min = self.get_parameter("angle_min").value
        self.angle_max = self.get_parameter("angle_max").value
        self.angle_increment = self.get_parameter("angle_increment").value
        publish_rate = self.get_parameter("publish_rate").value

        # QoS for sensor data
        sensor_qos = QoSProfile(
            depth=5,
            durability=DurabilityPolicy.VOLATILE,
            reliability=ReliabilityPolicy.BEST_EFFORT,
        )
        scan_qos = QoSProfile(
            depth=10,
            durability=DurabilityPolicy.VOLATILE,
            reliability=ReliabilityPolicy.RELIABLE,
        )

        self.depth_sub = self.create_subscription(
            Image, depth_topic, self._depth_cb, sensor_qos
        )
        self.info_sub = self.create_subscription(
            CameraInfo, depth_info_topic, self._info_cb, sensor_qos
        )
        self.scan_pub = self.create_publisher(LaserScan, scan_topic, scan_qos)

        self._latest_depth = None
        self._camera_info = None
        self._width = None
        self._height = None
        self._fx = None
        self._cx = None

        self._timer = self.create_timer(1.0 / publish_rate, self._publish)
        self.get_logger().info(
            f"Depth→Scan: {depth_topic} → {scan_topic} ({publish_rate} Hz)"
        )

    def _info_cb(self, msg: CameraInfo):
        self._camera_info = msg
        self._width = msg.width
        self._height = msg.height
        self._fx = msg.k[0]
        self._cx = msg.k[2]

    def _depth_cb(self, msg: Image):
        self._latest_depth = msg

    def _publish(self):
        if self._latest_depth is None or self._camera_info is None:
            return

        try:
            # Decode 16-bit depth (mm)
            depth = np.frombuffer(self._latest_depth.data, dtype=np.uint16)
            depth = depth.reshape(self._height, self._width).astype(np.float32) / 1000.0
        except Exception:
            return

        # Scan row (horizontal slice near center)
        row = self._height // 2
        depth_row = depth[
            max(0, row - self.scan_height // 2) : row + self.scan_height // 2, :
        ]
        depth_row = np.min(depth_row, axis=0)

        n_angles = int((self.angle_max - self.angle_min) / self.angle_increment) + 1
        ranges = [float("inf")] * n_angles

        for col in range(self._width):
            x = (col - self._cx) / self._fx
            angle = math.atan(x)
            if angle < self.angle_min or angle > self.angle_max:
                continue
            idx = int((angle - self.angle_min) / self.angle_increment)
            d = float(depth_row[col])
            if self.range_min <= d <= self.range_max:
                ranges[idx] = min(ranges[idx], d)

        # Replace inf with max range
        ranges = [r if math.isfinite(r) else self.range_max for r in ranges]

        scan = LaserScan()
        scan.header.stamp = self.get_clock().now().to_msg()
        scan.header.frame_id = self.scan_frame
        scan.angle_min = self.angle_min
        scan.angle_max = self.angle_max
        scan.angle_increment = self.angle_increment
        scan.range_min = self.range_min
        scan.range_max = self.range_max
        scan.ranges = ranges
        self.scan_pub.publish(scan)


def main(args=None):
    rclpy.init(args=args)
    node = DepthToScan()
    try:
        rclpy.spin(node)
    except KeyboardInterrupt:
        pass
    node.destroy_node()
    rclpy.shutdown()


if __name__ == "__main__":
    main()
