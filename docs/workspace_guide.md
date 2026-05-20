# Workspace Guide

> 工作空间结构、命名规范、扩展指南

---

## 1. Directory Layout

```
ros2_perception_nav_framework/          ← $WORKSPACE_ROOT
│
├── config/                             ← 全局参数（独立于编译产物）
│   ├── environment/fastdds.xml         ← DDS 配置
│   ├── robot/robot_params.yaml         ← 机器人硬件参数（单真相源）
│   ├── rosdep/base_deps.yaml           ← 自定义 rosdep 规则
│   ├── rviz/default.rviz               ← 默认 RViz 配置
│   ├── sensors/                        ← 传感器标定参数
│   └── nav2/                           ← Nav2 全局 override
│
├── docker/                             ← Docker 构建与编排
│   ├── Dockerfile.base                 ← 基础镜像
│   ├── Dockerfile.dev                  ← 开发镜像
│   ├── docker-compose.yml              ← 多服务编排
│   ├── .env / .env.local               ← 环境变量
│   └── configs/
│       ├── entrypoint.sh               ← 容器入口脚本
│       └── dds/fastdds.xml             ← DDS 模板
│
├── launch/                             ← 顶层 launch 编排
│   ├── system/                         ← 全系统启动
│   ├── perception/                     ← 感知模块启动
│   ├── navigation/                     ← 导航模块启动
│   ├── drivers/                        ← 传感器驱动启动
│   ├── control/                        ← 控制模块启动
│   └── debug/                          ← 调试工具启动
│
├── src/                                ← 所有 ROS2 package
│   ├── interfaces/                     ← 自定义接口层
│   │   ├── robot_msgs/                 ← 机器人专用消息
│   │   └── sensor_msgs/                ← 传感器消息（reserved）
│   │
│   ├── perception/                     ← 感知模块
│   │   ├── visual_slam/                ← VSLAM 包装器
│   │   ├── nvblox/                     ← Nvblox 包装器
│   │   ├── object_detection/           ← 目标检测（reserved）
│   │   └── sensor_fusion/              ← 多传感器融合（reserved）
│   │
│   ├── navigation/                     ← 导航模块
│   │   ├── nav2_bringup/               ← Nav2 配置+启动
│   │   └── path_planning/              ← 路径规划（reserved）
│   │
│   ├── control/                        ← 控制模块
│   │   └── robot_controller/           ← 运动控制器
│   │
│   ├── drivers/                        ← 驱动模块
│   │   ├── camera_driver/              ← 相机驱动
│   │   ├── imu_driver/                 ← IMU 驱动（reserved）
│   │   └── lidar_driver/               ← LiDAR 驱动（reserved）
│   │
│   ├── tools/                          ← 工具模块
│   │   ├── system_monitor/             ← 系统监控
│   │   └── data_recorder/              ← 数据录制
│   │
│   └── simulation/                     ← 仿真模块（reserved）
│       └── isaac_sim_bridge/           ← Isaac Sim 桥接
│
├── scripts/                            ← 构建与运维脚本
│   ├── setup_workspace.sh              ← 一次性环境初始化
│   └── build_all.sh                    ← colcon 编译脚本
│
├── docs/                               ← 文档
│   ├── README.md                       ← 文档索引
│   ├── system_overview.md              ← 系统架构
│   ├── docker_guide.md                 ← Docker 指南
│   └── ...                             ← 10+ 文档
│
├── data/                               ← 运行时数据（gitignored）
│   ├── bags/                           ← ROS2 bag 文件
│   ├── logs/                           ← 编译&运行日志
│   ├── maps/                           ← 保存的地图
│   └── calibrations/                   ← 传感器标定文件
│
├── notebooks/                          ← Jupyter 研究笔记
├── .devcontainer/                      ← VSCode DevContainer
├── .vscode/                            ← VSCode 配置
├── .ci/                                ← CI/CD 脚本
├── Makefile                            ← 快捷命令入口
├── .gitignore
└── .gitmodules
```

## 2. Package Structure Template

每个 package 遵循统一结构：

```
src/<module>/<package_name>/
├── CMakeLists.txt              ← colcon 编译入口
├── package.xml                 ← 依赖声明
├── setup.py                    ← Python 入口点（Python package）
│
├── <package_name>/             ← Python 源码
│   └── __init__.py
│
├── config/                     ← Package 专属参数
│   └── <name>_params.yaml
│
├── launch/                     ← Package 专属 launch（可独立启动）
│   └── <name>_bringup.launch.py
│
├── resource/                   ← ament index 标记
│   └── <package_name>
│
├── msg/                        ← 自定义消息（仅 interfaces）
├── srv/                        ← 自定义服务（仅 interfaces）
└── action/                     ← 自定义动作（仅 interfaces）
```

## 3. Naming Conventions

| 层级 | 规范 | 示例 |
|---|---|---|
| Package name | `snake_case` | `visual_slam`, `robot_controller` |
| Python package | `snake_case` | `nvblox_mapping`, `camera_driver` |
| Launch file | `<name>_bringup.launch.py` | `visual_slam_bringup.launch.py` |
| Config file | `<name>_params.yaml` | `nav2_params.yaml` |
| Node name | `snake_case` | `visual_slam_node`, `system_monitor` |
| Topic | `/module/verb_noun` | `/visual_slam/tracking/odometry` |
| Frame | `snake_case` | `base_link`, `camera_link` |

## 4. Adding a New Module

```bash
# 1. Create package directory
mkdir -p src/new_module/new_package/{new_package,config,launch,resource}

# 2. Create package.xml with proper deps
# 3. Create CMakeLists.txt or setup.py
# 4. Create resource/<package_name> marker
touch src/new_module/new_package/resource/new_package

# 5. Add parameter files to config/
# 6. Add launch file to launch/
# 7. Add module-level launch to launch/<module>/
# 8. Register in launch/system/system_bringup.launch.py
```

## 5. Configuration Philosophy

**参数优先级**（从高到低）：

```
1. launch 参数命令行 override    ← ros2 launch ... param:=value
2. Package 专属 config/ 文件    ← src/<pkg>/config/<name>_params.yaml
3. 全局 config/ 文件            ← config/robot/robot_params.yaml
4. 代码默认值                   ← 声明在 node 代码中
```

**原则**：
- 绝不在 launch 文件中硬编码参数
- 所有可调参数从 YAML 文件加载
- 机器人特定参数（尺寸、传感器位姿）在 `config/robot/robot_params.yaml`
- 算法参数（VSLAM 灵敏度、MPPI 权重）在各自 `config/`

## 6. Workspace Initialization Flow

```mermaid
sequenceDiagram
    participant H as Host (Jetson)
    participant S as scripts/setup_workspace.sh
    participant D as Docker
    participant W as /workspaces/ros2_framework

    H->>S: 1. Run setup
    S->>S: 2. Check prerequisites (docker, git, python3)
    S->>S: 3. Create data/ directories
    S->>S: 4. Copy DDS config template
    S->>S: 5. Create docker/.env.local
    S->>S: 6. Configure X11 passthrough
    S->>D: 7. Build docker images (if missing)
    S->>H: 8. Add ROS2 aliases to ~/.bashrc

    Note over H,W: Ready for development
    H->>D: make up (start container)
    H->>D: make shell (enter container)
    D->>W: /entrypoint.sh sources ROS2 + Isaac ROS
    D->>W: make build (colcon build)
```
