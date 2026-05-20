cmake_minimum_required(VERSION 3.8)
project(camera_driver)

find_package(ament_cmake REQUIRED)
find_package(ament_cmake_python REQUIRED)
find_package(rclpy REQUIRED)

ament_python_install_package(${PROJECT_NAME})

# Package-local config (realsense_params.yaml etc.)
install(DIRECTORY
  config/
  DESTINATION share/${PROJECT_NAME}/config
)

# Workspace-level camera configs (config/camera/)
install(DIRECTORY
  ../../../config/camera/
  DESTINATION share/${PROJECT_NAME}/config/camera
  FILES_MATCHING PATTERN "*.yaml"
)

# Workspace-level launch files (launch/sensors/, launch/drivers/)
install(FILES
  ../../../launch/sensors/camera.launch.py
  ../../../launch/drivers/sensors_bringup.launch.py
  DESTINATION share/${PROJECT_NAME}/launch
)

# SLAM launch files (launch/slam/)
install(DIRECTORY
  ../../../launch/slam/
  DESTINATION share/${PROJECT_NAME}/launch/slam
  FILES_MATCHING PATTERN "*.py"
)

# Workspace-level SLAM config
install(DIRECTORY
  ../../../config/slam/
  DESTINATION share/${PROJECT_NAME}/config/slam
  FILES_MATCHING PATTERN "*.yaml"
)

if(BUILD_TESTING)
  find_package(ament_lint_auto REQUIRED)
  ament_lint_auto_find_test_dependencies()
endif()

ament_package()
