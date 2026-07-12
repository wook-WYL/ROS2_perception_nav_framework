#!/usr/bin/env python3
"""
scan_simulator.py — Fake laser scan generator for AMCL localization testing.

Raycasts against the PGM static map from the robot's current pose (obtained
via TF: base_link → map) to produce realistic LaserScan messages.

Algorithm:
  1. Load PGM map from file (same format as generate_map.py)
  2. Get robot pose from TF (base_link in map frame)
  3. For each beam angle, step along the ray using Bresenham's line algorithm
  4. Return distance to first occupied cell, or range_max if no hit
  5. Publish sensor_msgs/LaserScan on /scan

Usage:
  python3 scripts/test/scan_simulator.py
"""

import math
import os
import signal
import numpy as np
import rclpy
from rclpy.node import Node
from sensor_msgs.msg import LaserScan
from tf2_ros import Buffer, TransformListener


# ---- Scan configuration ------------------------------------------------------
SCAN_ANGLE_MIN = -math.pi       # -180 degrees
SCAN_ANGLE_MAX = math.pi        # +180 degrees
SCAN_ANGLE_INC = math.pi / 180  # 1 degree resolution (360 beams)
SCAN_RANGE_MIN = 0.2            # meters
SCAN_RANGE_MAX = 12.0           # meters
SCAN_RATE = 10.0                # Hz
NOISE_STDDEV = 0.02             # small Gaussian noise on ranges (meters)

# ---- Map defaults (matches generate_map.py) ----------------------------------
MAP_RESOLUTION = 0.05           # m/pixel
MAP_ORIGIN_X = -5.0             # map origin in world coordinates
MAP_ORIGIN_Y = -5.0
FREE_VAL = 254
OCCUPIED_VAL = 0
UNKNOWN_VAL = 205


class ScanSimulator(Node):
    def __init__(self):
        super().__init__("scan_simulator")

        # Load map from file
        self._load_map()

        # TF listener to get robot pose in map frame
        self.tf_buffer = Buffer()
        self.tf_listener = TransformListener(self.tf_buffer, self)

        # Cached robot pose (prevents scan flicker during TF transient).
        # Initialized with valid default at map center — allows scan_simulator
        # to bootstrap /scan before AMCL publishes map→odom TF (chicken-and-egg).
        self._cached_pose = (0.0, 0.0, 0.0)  # (x, y, yaw)
        self._pose_valid = True  # start with default pose so /scan works immediately

        # Scan publisher
        self.scan_pub = self.create_publisher(LaserScan, "/scan", 10)
        self.timer = self.create_timer(1.0 / SCAN_RATE, self._publish_scan)

        # Precompute beam angles
        num_beams = int((SCAN_ANGLE_MAX - SCAN_ANGLE_MIN) / SCAN_ANGLE_INC) + 1
        self.beam_angles = [
            SCAN_ANGLE_MIN + i * SCAN_ANGLE_INC for i in range(num_beams)
        ]

        self.get_logger().info(
            f"Scan simulator ready: {num_beams} beams @ {SCAN_RATE} Hz, "
            f"map {self.map_width}x{self.map_height}"
        )

    # -- Map loading -----------------------------------------------------------
    def _load_map(self, pgm_path=None, yaml_path=None):
        """Load PGM map and extract metadata."""
        if pgm_path is None:
            script_dir = os.path.dirname(os.path.abspath(__file__))
            pgm_path = os.path.join(script_dir, "test_map.pgm")
            yaml_path = os.path.join(script_dir, "test_map.yaml")

        # Read YAML metadata
        resolution = MAP_RESOLUTION
        origin_x = MAP_ORIGIN_X
        origin_y = MAP_ORIGIN_Y
        if yaml_path and os.path.exists(yaml_path):
            with open(yaml_path) as f:
                for line in f:
                    line = line.strip()
                    if line.startswith("resolution:"):
                        resolution = float(line.split(":")[1].strip())
                    elif line.startswith("origin:"):
                        parts = line.split(":")[1].strip().strip("[]").split(",")
                        origin_x = float(parts[0].strip())
                        origin_y = float(parts[1].strip())

        # Read PGM
        with open(pgm_path, "rb") as f:
            header = f.readline().decode().strip()  # P5
            if header != "P5":
                raise ValueError(f"Unsupported PGM format: {header}")
            dims = f.readline().decode().strip()
            while dims.startswith("#"):
                dims = f.readline().decode().strip()
            self.map_width, self.map_height = map(int, dims.split())
            max_val_line = f.readline().decode().strip()
            data = np.frombuffer(f.read(), dtype=np.uint8)

        self.map_data = data.reshape((self.map_height, self.map_width))
        self.map_resolution = resolution
        self.map_origin_x = origin_x
        self.map_origin_y = origin_y

    # -- Coordinate conversion -------------------------------------------------
    def _world_to_grid(self, wx, wy):
        """Convert world coordinates (meters) to grid indices (row, col)."""
        col = int((wx - self.map_origin_x) / self.map_resolution)
        row = int((wy - self.map_origin_y) / self.map_resolution)
        return row, col

    def _is_occupied(self, row, col):
        """Check if a grid cell is occupied."""
        if row < 0 or row >= self.map_height or col < 0 or col >= self.map_width:
            return True  # out of bounds = obstacle
        val = self.map_data[row, col]
        return val <= 65  # occupied threshold (matches occupied_thresh: 0.65)

    # -- Raycasting ------------------------------------------------------------
    def _raycast(self, origin_x, origin_y, angle):
        """
        Cast a single ray from (origin_x, origin_y) at the given angle.
        Returns the distance to the first obstacle, or SCAN_RANGE_MAX.
        Uses Bresenham's line algorithm to step through grid cells.
        """
        # End point at max range
        end_x = origin_x + SCAN_RANGE_MAX * math.cos(angle)
        end_y = origin_y + SCAN_RANGE_MAX * math.sin(angle)

        # Start and end grid coordinates
        sr, sc = self._world_to_grid(origin_x, origin_y)
        er, ec = self._world_to_grid(end_x, end_y)

        # Bresenham line traversal
        dr = abs(er - sr)
        dc = abs(ec - sc)
        step_r = 1 if er > sr else -1
        step_c = 1 if ec > sc else -1

        r, c = sr, sc

        if dc > dr:
            # Shallow slope — step by column
            err = dc // 2
            while c != ec:
                if self._is_occupied(r, c):
                    break
                err -= dr
                if err < 0:
                    r += step_r
                    err += dc
                c += step_c
        else:
            # Steep slope — step by row
            err = dr // 2
            while r != er:
                if self._is_occupied(r, c):
                    break
                err -= dc
                if err < 0:
                    c += step_c
                    err += dr
                r += step_r

        if self._is_occupied(r, c):
            # Convert hit grid cell to world distance
            hit_x = self.map_origin_x + (c + 0.5) * self.map_resolution
            hit_y = self.map_origin_y + (r + 0.5) * self.map_resolution
            dist = math.hypot(hit_x - origin_x, hit_y - origin_y)
            return max(dist, SCAN_RANGE_MIN)
        else:
            return SCAN_RANGE_MAX

    # -- Scan publishing -------------------------------------------------------
    def _publish_scan(self):
        """Get robot pose via TF, raycast, and publish LaserScan.

        Uses a cached pose fallback: if TF lookup fails (e.g. during AMCL
        initialization or TF conflicts), the last known good pose is reused
        instead of dropping the scan frame. This prevents scan flicker.
        """
        now = self.get_clock().now().to_msg()

        # Get robot pose in map frame
        try:
            transform = self.tf_buffer.lookup_transform(
                "map", "base_link", rclpy.time.Time()
            )
            rx = transform.transform.translation.x
            ry = transform.transform.translation.y
            qz = transform.transform.rotation.z
            qw = transform.transform.rotation.w
            robot_yaw = math.atan2(2.0 * qw * qz, 1.0 - 2.0 * qz * qz)
            # Update cache on successful lookup
            self._cached_pose = (rx, ry, robot_yaw)
            self._pose_valid = True
        except Exception:
            if not self._pose_valid:
                # No cached pose available — skip this frame
                return
            # Use cached pose (prevents scan flicker during TF transients)
            rx, ry, robot_yaw = self._cached_pose

        # Raycast for each beam
        ranges = []
        for angle in self.beam_angles:
            world_angle = robot_yaw + angle
            dist = self._raycast(rx, ry, world_angle)
            # Add small noise for realism
            if dist < SCAN_RANGE_MAX:
                dist += np.random.normal(0, NOISE_STDDEV)
            ranges.append(float(max(dist, SCAN_RANGE_MIN)))

        # Build and publish LaserScan
        scan = LaserScan()
        scan.header.stamp = now
        scan.header.frame_id = "base_link"
        scan.angle_min = SCAN_ANGLE_MIN
        scan.angle_max = SCAN_ANGLE_MAX
        scan.angle_increment = SCAN_ANGLE_INC
        scan.time_increment = 0.0
        scan.scan_time = 1.0 / SCAN_RATE
        scan.range_min = SCAN_RANGE_MIN
        scan.range_max = SCAN_RANGE_MAX
        scan.ranges = ranges
        self.scan_pub.publish(scan)


def main():
    rclpy.init()
    node = ScanSimulator()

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
