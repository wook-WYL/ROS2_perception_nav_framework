# Robot status message (published at ~10Hz for health monitoring)
std_msgs/Header header

# Robot state
uint8 STATE_IDLE=0
uint8 STATE_MAPPING=1
uint8 STATE_NAVIGATING=2
uint8 STATE_EXPLORING=3
uint8 STATE_EMERGENCY=4
uint8 STATE_MANUAL=5
uint8 state

# Battery / power
float32 battery_voltage
float32 battery_percentage

# System health
float32 cpu_usage
float32 memory_usage
float32 gpu_usage
float32 gpu_temp

# Error codes (bitmask)
uint32 error_flags
uint32 ERROR_NONE=0
uint32 ERROR_LOW_BATTERY=1
uint32 ERROR_OBSTACLE=2
uint32 ERROR_LOCALIZATION_LOST=4
uint32 ERROR_SENSOR_FAULT=8
