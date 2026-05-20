# Aggregated perception output
std_msgs/Header header

# Detected objects
sensor_msgs/PointCloud2[] object_pointclouds
string[] detected_labels
float32[] confidences
geometry_msgs/Pose[] object_poses

# Terrain assessment
TerrainInfo terrain

# Free space (pointcloud of navigable area + drivable boundary)
sensor_msgs/PointCloud2 free_space
geometry_msgs/Polygon drivable_area
