# Terrain analysis output
std_msgs/Header header

# Traversability (0.0=impassable, 1.0=flat)
float32[] traversability_map
uint32 map_width
uint32 map_height
float32 map_resolution
geometry_msgs/Pose map_origin

# Terrain classification
string[] terrain_labels  # "flat", "rough", "slope", "stair", "gravel"
float32[] terrain_confidences
