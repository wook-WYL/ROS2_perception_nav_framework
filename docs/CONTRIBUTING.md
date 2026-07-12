# Contributing Guide

> 新开发人员上手指南 — 如何为本项目贡献代码和文档

---

## 1. 快速上手

### 环境搭建（一次性）

```bash
cd /home/jetson/workspaces
git clone <repo-url> ros2_perception_nav_framework
cd ros2_perception_nav_framework
bash scripts/setup_workspace.sh
source ~/.bashrc
```

### 日常开发

```bash
ros2-up                  # 启动 Docker 开发容器
ros2-framework           # 进入容器 shell
ros2-build               # 编译所有包
```

### 启动全系统

```bash
# 容器内部
ros2 launch system system_bringup.launch.py

# 或分模块启动
ros2 launch system system_bringup.launch.py enable_navigation:=false
```

**详细启动指南**：[docs/navigation/startup_guide.md](navigation/startup_guide.md)

---

## 2. 项目架构速览

```
ros2_perception_nav_framework/
├── config/          # 全局参数 (nav2, nvblox, slam, camera, robot)
├── docker/          # Dockerfile + docker-compose.yml
├── launch/          # 顶层 launch 编排 (system/perception/navigation/drivers)
├── scripts/         # 构建、调试、启动脚本
├── src/
│   ├── interfaces/  # robot_msgs (自定义消息/服务/动作)
│   ├── perception/  # visual_slam, nvblox_mapping
│   ├── navigation/  # nav2_bringup, costmap_bridge
│   ├── control/     # robot_controller
│   ├── drivers/     # camera_driver (Orbbec Gemini 335L)
│   └── tools/       # system_monitor, data_recorder
└── docs/            # 文档（就是这里）
```

---

## 3. 贡献代码

### 3.1 选择任务

1. 查看 GitHub Issues 中的 `good-first-issue` 标签
2. 查看 `docs/STATUS.md` 中标记为 `deprecated` 的文档
3. 查看 `src/` 中标记为 `TODO` 的桩实现

### 3.2 创建分支

```bash
git checkout main
git pull origin main
git checkout -b feature/my-feature
```

分支命名规范见 [GIT_WORKFLOW.md](GIT_WORKFLOW.md)。

### 3.3 开发

```bash
# 在容器内编辑代码（或使用 VSCode DevContainer）
# 编译
colcon build --packages-select <your-package> --symlink-install

# 测试
colcon test --packages-select <your-package>
colcon test-result --verbose

# 启动验证
ros2 launch system system_bringup.launch.py
```

### 3.4 提交

```bash
git add <files>
git commit -m "feat(scope): short description"
git push -u origin feature/my-feature
```

Commit message 采用 [Conventional Commits](https://www.conventionalcommits.org/) 规范。

### 3.5 创建 Pull Request

1. Push 分支后创建 PR
2. 填写 PR 描述模板
3. 确保至少 1 位 reviewer approve
4. Squash merge 到 main

---

## 4. 贡献文档

### 4.1 什么时候需要更新文档

| 代码变更 | 需要的文档更新 |
|---------|--------------|
| 新增 launch 参数 | 更新相应 launch 文档的 Arguments 表格 |
| 新增 topic | 更新 `topic_flow.md` |
| 新增 TF 帧 | 更新 `tf_tree.md` |
| 新增依赖 | 更新 `dependency.md` 和 `package.xml` |
| 修改启动流程 | 更新 `navigation/startup_guide.md`（权威来源） |
| 修改 Docker | 更新 `docker_guide.md` |
| 新增包 | 更新 `package_tree.md` + `workspace_guide.md` |

### 4.2 文档格式标准

见 [DOCUMENTATION_STANDARDS.md](DOCUMENTATION_STANDARDS.md)。

### 4.3 文档状态标记

每个文档头部应包含 frontmatter：

```markdown
---
status: current
last_verified: 2026-07-09
verified_against: launch/system/system_bringup.launch.py
---
```

状态类型：`current` / `outdated` / `deprecated` / `reference`

---

## 5. Code Review 检查清单

### 代码质量

- [ ] 变量/函数命名符合项目风格（`snake_case`）
- [ ] 无硬编码参数 — 使用 YAML config 或 DeclareLaunchArgument
- [ ] 无 `print()` 调试语句 — 使用 `ros2 logger`
- [ ] 异常处理完整（try/except for camera, tf, topic）
- [ ] 无过多注释掉的代码

### 功能正确性

- [ ] 通过 `colcon build` 编译
- [ ] 通过 `colcon test` 测试
- [ ] 启动后 `ros2 topic list` 验证话题正常
- [ ] `ros2 node list` 验证节点正常
- [ ] TF 树完整（`ros2 run tf2_tools view_frames`）

### 文档同步

- [ ] 修改的 launch 参数在文档中更新
- [ ] 新增 topic 在 `topic_flow.md` 中记录
- [ ] 新增 config 在 STATUS.md 中记录
- [ ] 如影响启动流程 — 更新 `startup_guide.md`

---

## 6. Launch 文件规范

### 分层结构

```
Tier 1: launch/system/system_bringup.launch.py      # 全系统编排
Tier 2: launch/<module>/<module>_bringup.launch.py   # 模块级
Tier 3: src/<pkg>/launch/<name>_bringup.launch.py    # 组件级
```

### 每个 launch 文件必须

- 开头包含 docstring 说明用途和用法
- 使用 `DeclareLaunchArgument` 声明所有可配置参数
- 使用 `IfCondition` / `UnlessCondition` 做条件启动
- 使用 `TimerAction` 做时序控制
- 使用 `PathJoinSubstitution` + `FindPackageShare` 做路径解析

### 禁止

- 在 launch 文件中硬编码参数值（应从 YAML 加载）
- 硬编码 topic/节点名称（应使用参数或 remappings）
- 在 launch 文件中写复杂逻辑（应移到 Python 节点中）

---

## 7. 配置规范

### 配置优先级

```
1. launch 命令行 override (最高)
2. Package config YAML
3. 全局 config/ 目录 YAML
4. 代码默认值 (最低)
```

### 配置文件位置

| 类型 | 位置 | 示例 |
|------|------|------|
| 全局配置 | `config/<module>/` | `config/nav2/nav2_params.yaml` |
| Package 配置 | `src/<pkg>/config/` | `src/perception/nvblox/config/nvblox_base.yaml` |

### 禁止在多个位置存放相同配置文件

如果一个配置文件在 `config/` 和 `src/<pkg>/config/` 都有副本，必须二选一，不能两个都维护。

---

## 8. 硬件平台

| 组件 | 型号 |
|------|------|
| 计算平台 | Jetson Orin NX (aarch64) |
| 操作系统 | Ubuntu 22.04 + JetPack 6.0 |
| ROS 版本 | ROS2 Humble |
| 深度相机 | **Orbbec Gemini 335L** (USB 3.0) |
| Docker 镜像 | `ros2_framework:dev` (本地构建) |

---

## 9. 关键 Topic 速查

| Topic | 发布者 | 用途 |
|-------|--------|------|
| `/camera/left_ir/image_raw` | orbbec_camera | VSLAM 左目输入 |
| `/camera/right_ir/image_raw` | orbbec_camera | VSLAM 右目输入 |
| `/camera/depth/image_raw` | orbbec_camera | Nvblox 深度输入 |
| `/visual_slam/tracking/odometry` | Isaac ROS VSLAM | 里程计 |
| `/nvblox_node/map_slice` | Nvblox | 占据栅格地图 |
| `/map` | costmap_bridge | Nav2 全局代价地图 |
| `/plan` | Nav2 planner | 全局路径 |
| `/cmd_vel` | Nav2 controller | 速度指令 |

---

## 10. 获取帮助

- **启动问题** → [docs/navigation/startup_guide.md](navigation/startup_guide.md)
- **Docker 问题** → [docs/docker_guide.md](docker_guide.md)
- **调试问题** → [docs/troubleshooting.md](troubleshooting.md)
- **架构问题** → [docs/system_overview.md](system_overview.md)
- **Git 工作流** → [docs/GIT_WORKFLOW.md](GIT_WORKFLOW.md)
- **文档标准** → [docs/DOCUMENTATION_STANDARDS.md](DOCUMENTATION_STANDARDS.md)
