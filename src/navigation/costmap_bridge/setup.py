from setuptools import setup
import os
from glob import glob

package_name = "costmap_bridge"

setup(
    name=package_name,
    version="0.1.0",
    packages=[package_name],
    data_files=[
        ("share/ament_index/resource_index/packages", ["resource/" + package_name]),
        ("share/" + package_name, ["package.xml"]),
        (os.path.join("share", package_name, "launch"), glob("launch/*.py")),
        (os.path.join("share", package_name, "config"), glob("config/*.yaml")),
    ],
    install_requires=["setuptools"],
    zip_safe=True,
    entry_points={
        "console_scripts": [
            "map_bridge = costmap_bridge.map_bridge:main",
            "depth_to_scan = costmap_bridge.depth_to_scan:main",
        ],
    },
)
