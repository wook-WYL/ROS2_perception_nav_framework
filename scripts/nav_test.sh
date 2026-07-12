#!/bin/bash
source /opt/ros/humble/setup.bash
source /workspaces/ros2_framework/install/setup.bash

ros2 launch /workspaces/ros2_framework/launch/navigation/navigation_pipeline.launch.py &
LPID=$!
sleep 14

echo "== 生命周期 =="
ros2 lifecycle list 2>/dev/null

echo "== 节点 =="
for node in controller_server planner_server behavior_server bt_navigator waypoint_follower velocity_smoother lifecycle_manager; do
    s=$(ros2 lifecycle get /$node 2>/dev/null | tail -1 | grep -oE "active|inactive|unconfigured|error" || echo "-")
    case "$s" in
        active)   echo "✅ $node" ;;
        inactive) echo "⚠️  $node ($s)" ;;
        *)        echo "❌ $node ($s)" ;;
    esac
done

kill $LPID 2>/dev/null; wait $LPID 2>/dev/null
