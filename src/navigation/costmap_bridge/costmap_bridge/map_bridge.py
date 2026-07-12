#!/usr/bin/env python3
"""Relays Nvblox occupancy grid → /map topic with TRANSIENT_LOCAL QoS for Nav2.

Nvblox publishes at /nvblox_node/map_slice with volatile QoS.
Nav2 static_layer expects /map with TRANSIENT_LOCAL QoS (late-joiner support).
This bridge republishes with correct QoS and optional frame_id fixup.
"""
import rclpy
from rclpy.node import Node
from rclpy.qos import QoSProfile, DurabilityPolicy, ReliabilityPolicy, HistoryPolicy
from nav_msgs.msg import OccupancyGrid


class MapBridge(Node):
    def __init__(self):
        super().__init__("map_bridge")

        # -- Parameters ---------------------------------------------------------
        self.declare_parameter("input_topic", "/nvblox_node/static_occupancy_grid")
        self.declare_parameter("output_topic", "/map")
        self.declare_parameter("global_frame", "map")
        self.declare_parameter("publish_rate", 2.0)

        input_topic = self.get_parameter("input_topic").value
        output_topic = self.get_parameter("output_topic").value
        self.global_frame = self.get_parameter("global_frame").value
        publish_rate = self.get_parameter("publish_rate").value

        # -- Subscriber: best-effort volatile (match Nvblox output) -------------
        sub_qos = QoSProfile(
            depth=10,
            durability=DurabilityPolicy.VOLATILE,
            reliability=ReliabilityPolicy.RELIABLE,
        )
        self.sub = self.create_subscription(
            OccupancyGrid, input_topic, self._cb, sub_qos
        )

        # -- Publisher: transient-local (Nav2 late-joiner requirement) ----------
        pub_qos = QoSProfile(
            depth=1,
            durability=DurabilityPolicy.TRANSIENT_LOCAL,
            reliability=ReliabilityPolicy.RELIABLE,
        )
        self.pub = self.create_publisher(OccupancyGrid, output_topic, pub_qos)

        self._latest = None
        self._timer = self.create_timer(1.0 / publish_rate, self._publish)
        self.get_logger().info(
            f"Map bridge: {input_topic} → {output_topic} "
            f"(frame={self.global_frame}, {publish_rate} Hz)"
        )

    def _cb(self, msg: OccupancyGrid):
        self._latest = msg

    def _publish(self):
        if self._latest is None:
            return
        # Fix frame_id if needed — Nvblox may use "map" already, but ensure it
        out = OccupancyGrid()
        out.header.stamp = self.get_clock().now().to_msg()
        out.header.frame_id = self.global_frame
        out.info = self._latest.info
        out.data = self._latest.data
        self.pub.publish(out)


def main(args=None):
    rclpy.init(args=args)
    node = MapBridge()
    try:
        rclpy.spin(node)
    except KeyboardInterrupt:
        pass
    node.destroy_node()
    rclpy.shutdown()


if __name__ == "__main__":
    main()
