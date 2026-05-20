# 工作空间指南

> 工作空间结构、命名规范、扩展方法

---

## 1. 目录布局

```
ros2_perception_nav_framework/          ← $WORKSPACE_ROOT
│
├── config/                             ← 全局参数（独立于编译产物）
│   ├── environment/fastdds.xml         ← DDS 配置
│   ├── robot/robot_params.yaml         ← 机器人硬件参数（单一真相源）
│   ├── rosdep/base_deps.yaml           ← 自定义 rosdep 规则
│   ├── rviz/default.rviz               ← 默认 RViz 配置
│   ├── sensors/                        ← 传感器标定参数
│   └── nav2/                           ← Nav2 全局覆盖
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
├── src/                                ← 所有 ROS2 包
│   ├── interfaces/                     ← 自定义接口层
│   │   ├── robot_msgs/                 ← 机器人专用消息
│   │   └── sensor_msgs/                ← 传感器消息（预留）
│   │
│   ├── perception/                     ← 感知模块
│   │   ├── visual_slam/                ← VSLAM 包装器
│   │   ├── nvblox/                     ← Nvblox 包装器
│   │   ├── object_detection/           ← 目标检测（预留）
│   │   └── sensor_fusion/              ← 多传感器融合（预留）
│   │
│   ├── navigation/                     ← 导航模块
│   │   ├── nav2_bringup/               ← Nav2 配置+启动
│   │   └── path_planning/              ← 路径规划（预留）
│   │
│   ├── control/                        ← 控制模块
│   │   └── robot_controller/           ← 运动控制器
│   │
│   ├── drivers/                        ← 驱动模块
│   │   ├── camera_driver/              ← 相机驱动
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
├── docs/                               ← 文档（中英文）
├── data/                               ← 运行时数据（gitignored）
├── notebooks/                          ← Jupyter 研究笔记
├── .devcontainer/                      ← VSCode DevContainer
├── .vscode/                            ← VSCode 配置
├── .ci/                                ← CI/CD 脚本
├── Makefile                            ← 快捷命令入口
├── .gitignore
└── .gitmodules
```

## 2. 包结构模板

每个包遵循统一结构：

```
src/<module>/<package_name>/
├── CMakeLists.txt              ← colcon 编译入口
├── package.xml                 ← 依赖声明
├── setup.py                    ← Python 入口点（Python 包）
│
├── <package_name>/             ← Python 源码
│   └── __init__.py
│
├── config/                     ← 包专属参数
│   └── <name>_params.yaml
│
├── launch/                     ← 包专属 launch（可独立启动）
│   └── <name>_bringup.launch.py
│
├── resource/                   ← ament 索引标记
│   └── <package_name>
│
├── msg/                        ← 自定义消息（仅 interfaces）
├── srv/                        ← 自定义服务（仅 interfaces）
└── action/                     ← 自定义动作（仅 interfaces）
```

## 3. 命名规范

| 层级 | 规范 | 示例 |
|---|---|---|
| 包名 | `snake_case` | `visual_slam`、`robot_controller` |
| Python 包 | `snake_case` | `nvblox_mapping`、`camera_driver` |
| Launch 文件 | `<name>_bringup.launch.py` | `visual_slam_bringup.launch.py` |
| 配置文件 | `<name>_params.yaml` | `nav2_params.yaml` |
| 节点名 | `snake_case` | `visual_slam_node`、`system_monitor` |
| Topic | `/模块/动词_名词` | `/visual_slam/tracking/odometry` |
| 坐标系 | `snake_case` | `base_link`、`camera_link` |

## 4. 新增模块流程

```bash
# 1. 创建包目录
mkdir -p src/new_module/new_package/{new_package,config,launch,resource}

# 2. 创建 package.xml（含正确依赖）
# 3. 创建 CMakeLists.txt 或 setup.py
# 4. 创建 resource/<package_name> 标记文件
touch src/new_module/new_package/resource/new_package

# 5. 在 config/ 中添加参数文件
# 6. 在 launch/ 中添加启动文件
# 7. 在 launch/<module>/ 中添加模块级启动文件
# 8. 在 launch/system/system_bringup.launch.py 中注册
```

## 5. 配置原则

**参数优先级**（从高到低）：

```
1. launch 命令行覆盖            ← ros2 launch ... param:=value
2. 包专属 config/ 文件        ← src/<pkg>/config/<name>_params.yaml
3. 全局 config/ 文件           ← config/robot/robot_params.yaml
4. 代码默认值                  ← 声明在节点代码中
```

**原则**：
- 绝不在 launch 文件中硬编码参数
- 所有可调参数从 YAML 文件加载
- 机器人特定参数（尺寸、传感器位姿）在 `config/robot/robot_params.yaml`
- 算法参数（VSLAM 灵敏度、MPPI 权重）在各自 `config/` 中

## 6. 工作空间初始化流程

```mermaid
sequenceDiagram
    participant H as 宿主机（Jetson）
    participant S as scripts/setup_workspace.sh
    participant D as Docker
    participant W as /workspaces/ros2_framework

    H->>S: 1. 运行初始化脚本
    S->>S: 2. 检查前置条件（docker、git、python3）
    S->>S: 3. 创建 data/ 目录
    S->>S: 4. 复制 DDS 配置模板
    S->>S: 5. 创建 docker/.env.local
    S->>S: 6. 配置 X11 透传
    S->>D: 7. 构建 Docker 镜像（如缺失）
    S->>H: 8. 添加 ROS2 别名到 ~/.bashrc

    Note over H,W: 就绪，可以开始开发
    H->>D: make up（启动容器）
    H->>D: make shell（进入容器）
    D->>W: /entrypoint.sh 加载 ROS2 + Isaac ROS
    D->>W: make build（colcon 编译）
```
