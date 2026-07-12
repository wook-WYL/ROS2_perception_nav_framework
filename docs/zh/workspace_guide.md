---
status: current
last_verified: 2026-07-09
verified_against: launch/system/system_bringup.launch.py + src/ directory structure
translated_from: docs/workspace_guide.md
translated_date: 2026-07-09
---

# 工作空间指南

> 工作空间结构、命名规范、扩展指南

---

## 1. 目录布局

```
ros2_perception_nav_framework/          ← $WORKSPACE_ROOT
│
├── config/                             ← 全局参数（独立于编译产物）
│   ├── camera/gemini335l_params.yaml   ← Gemini 335L 相机配置
│   ├── environment/fastdds.xml         ← DDS 配置
│   ├── robot/robot_params.yaml         ← 机器人硬件参数（单一真实来源）
│   ├── rosdep/base_deps.yaml           ← 自定义 rosdep 规则
│   ├── rviz/                           ← RViz 配置 (default, nav, nvblox)
│   ├── slam/visual_slam_params.yaml    ← VSLAM 参数
│   └── nav2/                           ← Nav2 全局配置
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
│   ├── sensors/                        ← 相机 launch
│   ├── control/                        ← 控制模块启动
│   └── debug/                          ← 调试工具启动
│
├── src/                                ← 所有 ROS2 package
│   ├── interfaces/                     ← 自定义接口层
│   │   └── robot_msgs/                 ← 机器人专用消息 (4 msg + 1 srv + 1 action)
│   │
│   ├── perception/                     ← 感知模块
│   │   ├── visual_slam/                ← VSLAM 包装器 (package: visual_slam)
│   │   ├── nvblox/                     ← Nvblox 包装器 (package: nvblox_mapping)
│   │   ├── object_detection/           ← 目标检测（预留）
│   │   └── sensor_fusion/              ← 多传感器融合（预留）
│   │
│   ├── navigation/                     ← 导航模块
│   │   ├── nav2_bringup/               ← Nav2 配置+启动
│   │   ├── costmap_bridge/             ← QoS 桥接器
│   │   └── path_planning/              ← 路径规划（预留）
│   │
│   ├── control/                        ← 控制模块
│   │   └── robot_controller/           ← 运动控制器
│   │
│   ├── drivers/                        ← 驱动模块
│   │   ├── camera_driver/              ← 相机驱动（含 OrbbecSDK_ROS2）
│   │   ├── imu_driver/                 ← IMU 驱动（预留）
│   │   └── lidar_driver/               ← LiDAR 驱动（预留）
│   │
│   ├── tools/                          ← 工具模块
│   │   ├── system_monitor/             ← 系统监控
│   │   └── data_recorder/              ← 数据录制
│   │
│   └── simulation/                     ← 仿真模块（预留）
│       └── isaac_sim_bridge/           ← Isaac Sim 桥接
│
├── scripts/                            ← 构建与运维脚本
│   ├── setup_workspace.sh              ← 一次性环境初始化
│   └── build_all.sh                    ← colcon 编译脚本
│
├── docs/                               ← 文档
│   ├── README.md                       ← 文档索引
│   ├── STATUS.md                       ← 文档状态清单
│   ├── GIT_WORKFLOW.md                 ← Git 协作规范
│   ├── CONTRIBUTING.md                 ← 贡献指南
│   ├── DOCUMENTATION_STANDARDS.md       ← 文档编写规范
│   ├── system_overview.md              ← 系统架构
│   ├── docker_guide.md                 ← Docker 指南
│   └── ...                             ← 15+ 文档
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

## 2. Package 命名规范

> **注意**: 目录名和 package 名可能不同。

| 目录路径 | Package 名 | launch 命令中的名称 |
|----------|-----------|-------------------|
| `src/perception/visual_slam/` | `visual_slam` | `ros2 launch visual_slam ...` |
| `src/perception/nvblox/` | `nvblox_mapping` | `ros2 launch nvblox_mapping ...` |
| `src/navigation/nav2_bringup/` | `nav2_bringup` | `ros2 launch nav2_bringup ...` |
| `src/navigation/costmap_bridge/` | `costmap_bridge` | `ros2 launch costmap_bridge ...` |
| `src/drivers/camera_driver/` | `camera_driver` | `ros2 launch camera_driver ...` |

在 `ros2 launch` 命令中，始终使用 `package.xml` 中声明的 **package 名**，而非目录名。

## 3. Package 结构模板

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

## 4. 命名规范

| 层级 | 规范 | 示例 |
|------|------|------|
| Package name | `snake_case` | `visual_slam`, `robot_controller` |
| Python package | `snake_case` | `nvblox_mapping`, `camera_driver` |
| Launch file | `<name>_bringup.launch.py` | `visual_slam_bringup.launch.py` |
| Config file | `<name>_params.yaml` | `nav2_params.yaml` |
| Node name | `snake_case` | `visual_slam_node`, `system_monitor` |
| Topic | `/module/verb_noun` | `/visual_slam/tracking/odometry` |
| Frame | `snake_case` | `base_link`, `camera_link` |

## 5. 添加新模块

```bash
# 1. 创建 package 目录
mkdir -p src/new_module/new_package/{new_package,config,launch,resource}

# 2. 创建 package.xml 并声明正确的依赖
# 3. 创建 CMakeLists.txt 或 setup.py
# 4. 创建 resource/<package_name> 标记文件
touch src/new_module/new_package/resource/new_package

# 5. 将参数文件添加到 config/
# 6. 将 launch 文件添加到 launch/
# 7. 将模块级 launch 添加到 launch/<module>/
# 8. 在 launch/system/system_bringup.launch.py 中注册
```

## 6. 配置原则

**参数优先级**（从高到低）：

```
1. launch 参数命令行覆盖          ← ros2 launch ... param:=value
2. Package 专属 config/ 文件      ← src/<pkg>/config/<name>_params.yaml
3. 全局 config/ 文件              ← config/robot/robot_params.yaml
4. 代码默认值                     ← 声明在 Node 代码中
```

**原则**：
- 绝不在 launch 文件中硬编码参数
- 所有可调参数从 YAML 文件加载
- 机器人特定参数（尺寸、传感器位姿）在 `config/robot/robot_params.yaml`
- 算法参数（VSLAM 灵敏度、MPPI 权重）在各自 `config/` 目录
- 同一配置文件不应在 `config/` 和 `src/<pkg>/config/` 中重复存放

## 7. 工作空间初始化流程

```mermaid
sequenceDiagram
    participant H as Host (Jetson)
    participant S as scripts/setup_workspace.sh
    participant D as Docker
    participant W as /workspaces/ros2_framework

    H->>S: 1. 运行 setup
    S->>S: 2. 检查前置条件 (docker, git, python3)
    S->>S: 3. 创建 data/ 目录
    S->>S: 4. 复制 DDS 配置模板
    S->>S: 5. 创建 docker/.env.local
    S->>S: 6. 配置 X11 直通
    S->>D: 7. 构建 Docker 镜像 (如缺失)
    S->>H: 8. 将 ROS2 别名添加到 ~/.bashrc

    Note over H,W: 开发环境就绪
    H->>D: make up (启动容器)
    H->>D: make shell (进入容器)
    D->>W: /entrypoint.sh 加载 ROS2 + Isaac ROS
    D->>W: make build (colcon build)
```
