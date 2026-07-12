# Docker 配置审计

**日期**：2026-05-20
**运行时**：nvidia-container-runtime

---

## 当前容器状态

### 运行中的容器

| 容器 | 镜像 | 状态 | 运行时间 | CPU | RAM |
|------|------|------|---------|-----|-----|
| ros2_mapping | isaac_ros_dev-aarch64:latest | 运行中 | 8h+ | 65% | 771 MB |

**备注**：原计划 Nav2 独立容器（Container B）已合并至 ros2_mapping 容器内运行，通过独立启动脚本 `scripts/launch_nav2.py` 管理。

### 已停止/退出的容器

| 容器 | 退出代码 | 时间 | 备注 |
|------|---------|------|------|
| ros2_framework_shell | 137 (SIGKILL) | 5 月 17 日 | OOM Kill |

## 容器配置分析

### ros2_mapping（直接 `docker run`）

```bash
docker run --rm -it \
  --name ros2_mapping \
  --runtime=nvidia --gpus all \
  --network host \
  --privileged \
  --ipc host --pid host \
  --shm-size=256m \                   # ✅ 已修复
  --restart=unless-stopped \          # ✅ 已修复
  -e DISPLAY=:0 \
  -e ROS_DOMAIN_ID=99 \              # ✅ 已验证
  -e RMW_IMPLEMENTATION=rmw_fastrtps_cpp \
  -v /dev:/dev \
  -v <workspace>:/workspaces/ros2_framework:rw \
  -v <isaac_ros>:/workspaces/isaac_ros-dev:ro \
  isaac_ros_dev-aarch64:latest
```

### 发现的问题及修复状态

#### 问题 1：无重启策略（严重）✅ 已修复

`--rm` 标志意味着容器退出时自动删除。未设置重启策略（`RestartPolicy: "no"`）。容器崩溃后永久丢失。

**修复**：添加重启策略：
```bash
docker run --restart=unless-stopped ...   # ✅ 已应用到 run_mapping_docker.sh
# 或在 docker-compose 中：
restart: unless-stopped                     # ✅ 已应用到 docker-compose.yml
```

#### 问题 2：缺失 `--shm-size`（中等）✅ 已修复

默认 `/dev/shm` 为 64 MB。ROS2 节点使用共享内存进行进程内通信和 DDS 共享内存传输。多图像 Topic 场景下 64 MB 不足。

**修复**：
```bash
docker run --shm-size=256m ...   # ✅ 已应用
# 或在 docker-compose 中：
shm_size: "256m"                   # ✅ 已应用
```

#### 问题 3：`--privileged` 标志（中等）⚠️

容器以完整宿主机权限运行。虽然访问 `/dev` 设备和 GPU 时需要，但若机器人联网则存在安全隐患。

**修复方案**：针对特定设备使用 `--device` 替代 `--privileged`：
```bash
--device=/dev/video0:/dev/video0
--device=/dev/ttyUSB0:/dev/ttyUSB0
```
如果 `--device` 过滤对相机无效，保留 `--privileged`。

#### 问题 4：容器未通过 docker-compose 管理（中等）⚠️

`ros2_mapping` 容器通过 Shell 脚本（`scripts/run_mapping_docker.sh`）启动，而非 `docker compose`。这意味着：
- 无 `docker compose up -d` 一键重启所有服务
- 无 `docker compose down` 清理
- 未配置 healthcheck
- 服务间无依赖管理

`docker/docker-compose.yml` 定义了所有带 profiles 的服务，但未被使用。

**当前方案**：Nav2 已合并至 ros2_mapping 容器，通过 `scripts/launch_nav2.py` 启动。长期应迁移到完整 docker-compose 编排。

**修复方案**：使用 docker-compose 管理所有服务：
```bash
docker compose -f docker/docker-compose.yml --profile perception up -d
docker compose -f docker/docker-compose.yml --profile navigation up -d
```

#### 问题 5：PID 命名空间 = host（信息）

`--pid host` 允许容器查看宿主机进程。便于调试但阻止进程隔离。生产环境建议移除此配置。

#### 问题 6：IPC 命名空间 = host（信息）

`--ipc host` 是跨容器基于 SHM 的 DDS 传输所必需的。当前 FastDDS 配置中 SHM 已禁用，此选项虽无必要但无害。

#### 问题 7：卷挂载写入权限（中等）⚠️

工作空间挂载为 `:rw`，Isaac ROS 工作空间为 `:ro`。Isaac ROS 预编译库正确地设为只读，但工作空间的写入访问意味着有缺陷的节点可能损坏源文件。

**修复方案**：生产环境将工作空间挂载为 `:ro`，日志和 bag 使用单独的写入卷。

#### 问题 8：相机驱动未容器化（中等）⚠️

相机驱动（`orbbec_camera_node`）设计运行在宿主机上（未容器化）。这形成了部分系统运行在裸金属、部分在 Docker 中的分离架构。此方案有效但意味着：
- 相机崩溃不受 Docker 重启策略管理
- 宿主机与容器间的 DDS 发现必须仔细配置
- 宿主机环境变量污染可能影响相机节点

**当前方案**：相机在宿主机上通过 `ros2 launch camera_driver camera.launch.py enable_imu:=false` 直接启动。使用 systemd 或 supervisord 进行进程管理。

#### 问题 9：无 Healthcheck（中等）⚠️

Shell 脚本和 docker-compose 均未为容器定义 healthcheck。

**修复方案**：
```yaml
healthcheck:
  test: ["CMD", "bash", "-c", "source /opt/ros/humble/setup.bash && ros2 topic list | grep visual_slam"]
  interval: 30s
  timeout: 10s
  retries: 3
```

## Docker Compose 配置审查

已有的 `docker/docker-compose.yml` 结构良好：
- 可复用的 anchors（`x-ros-base`）✅
- 基于 profile 的服务选择 ✅
- 命名卷持久化 ✅
- GPU 设备预留 ✅

**docker-compose.yml 已修复的缺失项**：
1. ✅ `restart: unless-stopped` — 已添加到所有服务
2. ✅ `shm_size: "256m"` — 已添加
3. ⚠️ `healthcheck` 块 — 待添加
4. ⚠️ 服务依赖（`depends_on`）— 待添加

## 建议措施（按优先级排列）

1. ✅ **添加重启策略**（`restart: unless-stopped`）到所有服务
2. ✅ **增大 SHM** 至 256 MB
3. 🔶 **迁移到完整的 docker-compose 编排**（停止使用直接 `docker run`）
4. **添加 healthcheck** 到关键服务
5. **将相机驱动容器化**（或使用 systemd 管理宿主机进程）
6. **添加 Docker 容器日志轮转**
7. **在可行的情况下使用 `--device` 替代 `--privileged`**
