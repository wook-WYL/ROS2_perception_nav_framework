# High-level task command (from planning layer to execution)
std_msgs/Header header

uint8 TASK_NAVIGATE=0
uint8 TASK_EXPLORE=1
uint8 TASK_PATROL=2
uint8 TASK_DOCK=3
uint8 TASK_IDLE=4
uint8 TASK_EMERGENCY_STOP=5
uint8 task_type

# Waypoint for NAVIGATE
geometry_msgs/PoseStamped target_pose

# Task parameters (JSON string for extensibility)
string parameters_json

# Priority (0=highest)
uint8 priority
