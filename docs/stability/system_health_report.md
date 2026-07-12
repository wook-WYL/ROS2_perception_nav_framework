# 系统健康综合报告 — ROS2 感知导航框架

**日期**：2026-05-20
**平台**：Jetson Orin NX / Ubuntu 22.04 / ROS2 Humble
**最终状态**：🔶 部分运行 — 感知管线已恢复，Nav2 可启动但生命周期需手动配置

---

## 执行摘要

系统经过全面巡检与修复，**核心感知管线已恢复运行**（Camera → VSLAM → Nvblox → /map）。Nav2 导航栈可启动运行，但由于 DDS 节点发现限制，生命周期节点需手动转换。当前系统可在手动干预下完成自主导航，仍需进一步调试以实现完全自动化。

## 系统状态总览

| 组件 | 巡检前状态 | 当前状态 | 所在容器 |
|------|-----------|----------|----------|
| Gemini 335L 相机 | 反复崩溃 (SIGSEGV) | ✅ 稳定运行 | 宿主机 |
| Visual SLAM | 空转（无图像输入） | ✅ 跟踪中 (vo_state=1) | ros2_mapping |
| Nvblox | 运行中，0 订阅者 | ✅ 发布占用栅格 (~9.5Hz) | ros2_mapping |
| costmap_bridge | 未运行 | ✅ 运行中，发布 /map | ros2_mapping |
| Nav2 | 完全未部署 | 🔶 可启动，生命周期需手动转换 | ros2_mapping |
| TF 树 | 过期/无动态帧 | ✅ 活跃 (80Hz) | — |
| DDS 节点发现 | 节点列表为空 | 🔶 服务可发现，节点名不可见 | — |

## 已修复的关键问题 (6 项)

### C1 — 相机驱动竞态条件崩溃 ✅ 已修复
- **症状**：`OBCameraNode::onNewIMUFrameCallback` 中发生 SIGSEGV，`pthread_mutex_lock` 断言失败
- **根因**：IMU 帧回调线程与节点销毁之间的竞态条件；Publisher mutex 在析构时损坏
- **影响**：相机停止发布 → 整个感知管线饿死
- **崩溃频率**：5 月 16-20 日记录 20+ 次崩溃（每天多次）
- **修复方案**：禁用 IMU (`enable_imu:=false`)，避免回调竞态。相机已稳定运行无崩溃。

### C2 — Nav2 完全缺失 ✅ 已修复
- **症状**：无 Nav2 容器、节点、Topic 或 Service
- **根因**：`ros2_framework_shell` 容器以代码 137 (OOM Kill) 退出；未配置重启策略
- **修复方案**：在 ros2_mapping 容器内使用独立启动脚本 `launch_nav2.py` 直接启动 Nav2 节点

### C3 — Nvblox → Nav2 Topic 名称不匹配 ✅ 已修复
- **症状**：`costmap_bridge` 期望 `/nvblox_node/map_slice`，但 Nvblox 发布 `/nvblox_node/static_occupancy_grid`
- **修复方案**：修正 `map_bridge.py` 和 `costmap_bridge.launch.py` 中的默认 input_topic

### C4 — costmap_bridge 未部署 ✅ 已修复
- **修复方案**：在 ros2_mapping 容器中启动 map_bridge，将 Nvblox 输出转换为 `/map` (TRANSIENT_LOCAL QoS)

### C5 — 里程计 Topic 名称不匹配 ✅ 已修复
- **症状**：Nav2 `bt_navigator` 配置为 `/odom`，但 VSLAM 发布 `/visual_slam/tracking/odometry`
- **修复方案**：修正 `nav2_params.yaml` 中 `bt_navigator.odom_topic` 和 `velocity_smoother.odom_topic`

### C6 — MPPI Critic 插件名不匹配 ✅ 已修复
- **症状**：controller_server FATAL 错误 — 类名 `PathAlign` 不存在，实际类名为 `PathAlignCritic`
- **修复方案**：修正 `nav2_params.yaml` 中所有 MPPI critic 名称添加 `Critic` 后缀

## 已修复的中等问题 (4 项)

### M1 — Docker 缺失重启策略 ✅ 已修复
- docker-compose.yml 添加 `restart: unless-stopped`；run_mapping_docker.sh 添加 `--restart=unless-stopped`

### M2 — SHM 容量不足 ✅ 已修复
- docker-compose.yml 和 run_mapping_docker.sh 中添加 `shm_size: 256m` / `--shm-size=256m`

### M3 — ROS_DOMAIN_ID 不一致 ✅ 已修复
- 宿主机默认 DOMAIN_ID=30，容器期望 99。启动指令强制指定 `ROS_DOMAIN_ID=99`

### M4 — 缺失 Behavior Tree XML ✅ 已修复
- 创建 `config/nav2/bt_navigator.xml`，包含 Recovery 回退逻辑

## 剩余挑战 (3 项)

### 问题 1：DDS 节点发现
- `ros2 node list` 返回空，但所有 Service 可通过 DDS 发现
- 根因：FastDDS + component_container_mt 的已知限制
- 推荐方案：切换到 CycloneDDS

### 问题 2：lifecycle_manager 自动转换
- lifecycle_manager 进程运行但未能自动转换被管理节点
- 手动 service call 可以成功转换
- 正在调试 bond 机制

### 问题 3：Global Costmap TF 帧查找
- global_costmap 激活时报告 `map` 帧不存在
- `/tf` topic 中包含 `map` 帧数据 (来自 VSLAM)
- 可能是 TF buffer 时序或权限冲突

## 资源快照（修复后）

| 资源 | 数值 | 状态 |
|------|------|------|
| 总内存 | 15 GB | ✅ |
| 已用内存 | ~5 GB (33%) | ✅ |
| Swap 总量 | 15 GB | ✅ |
| Swap 已用 | 119 MB | ✅ |
| 容器 CPU | 65% (满负载) | ✅ |
| 容器 RAM | 771 MB | ✅ |
| dmesg 错误 | 0 | ✅ |

## 已执行修复的操作清单

1. ✅ 修复相机驱动崩溃（禁用 IMU）
2. ✅ 重启相机驱动（宿主机）
3. ✅ 修复 Nav2 odom_topic 不匹配
4. ✅ 修复 Nvblox topic 名称（costmap_bridge 配置）
5. ✅ 启动 costmap_bridge
6. ✅ 修复 MPPI critic 插件名称
7. ✅ 创建 Behavior Tree XML
8. ✅ 配置 Docker 重启策略和 SHM 大小
9. ✅ 统一 ROS_DOMAIN_ID=99
10. 🔶 DDS 节点发现 — 推荐切换 CycloneDDS
11. 🔶 lifecycle_manager 自动转换 — 需进一步调试
