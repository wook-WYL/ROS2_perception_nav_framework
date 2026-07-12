---
status: current
last_verified: 2026-07-12
verified_against: scripts/test/*.py + scripts/test/*.sh + config/nav2/bt_navigator.xml
---

# Phase 1: Nav2 静态地图独立仿真测试

> 在无真实传感器（VSLAM、深度相机、Nvblox）的情况下，使用静态 PGM 地图 + 仿真 TF + 仿真里程计，独立验证 Nav2 导航栈（Smac Hybrid-A* 规划器 + MPPI 控制器）的完整链路。

---

## 1. 目标与范围

### 1.1 测试目标

| 验证项 | 方法 |
|--------|------|
| 地图加载 | `nav2_map_server` 加载 PGM 地图，发布 `/map` |
| TF 坐标树 | 静态广播器发布 `map → odom → base_link` |
| 全局代价地图 | `static_layer` 从 `/map` 构建 + `inflation_layer` 膨胀 |
| 路径规划 | `SmacPlannerHybrid`（Reeds-Shepp 运动模型）在 RViz 中生成路径 |
| 轨迹跟踪 | `MPPIController` 生成 `/cmd_vel` 速度指令 |
| 代价地图更新 | 全局代价地图随路径变化更新障碍物信息 |

### 1.2 不包含的内容（留给 Phase 2）

- 仿真里程计运动（Phase 1 机器人静止于原点）
- AMCL 定位（无 `/scan` 数据）
- Robot Controller（不驱动真实电机）
- 局部代价地图障碍物标记（无深度相机点云）

---

## 2. 架构概览

### 2.1 数据流

```mermaid
graph TB
    subgraph "仿真数据源 Phase 1"
        A[test_map.pgm] --> B[nav2_map_server]
        C[static_tf_broadcaster.py] --> D[/tf_static]
        E[fake_odom_publisher.py] --> F[/visual_slam/tracking/odometry]
        E --> G[/tf]
    end

    subgraph "Nav2 导航栈"
        B --> H[Global Costmap<br/>static_layer + inflation]
        H --> I[Planner Server<br/>Smac Hybrid-A*]
        I --> J[/plan]
        J --> K[Controller Server<br/>MPPI]
        K --> L[/cmd_vel]
        D --> M[TF Buffer<br/>map → odom]
        G --> M
        M --> H
        M --> N[Local Costmap<br/>rolling window]
    end

    subgraph "验证工具"
        J --> O[RViz: 查看路径]
        L --> P[ros2 topic echo]
        H --> O
    end
```

### 2.2 TF 坐标树

```
map ──(identity)──> odom ──(identity)──> base_link
  ↑                    ↑
  static_tf            fake_odom + TF
  broadcaster          publisher
```

### 2.3 文件清单

```
scripts/test/
├── generate_map.py           # PGM 地图生成器
├── static_tf_broadcaster.py  # map→odom 静态 TF 广播
├── fake_odom_publisher.py    # 仿真里程计 + odom→base_link TF
├── test_map.pgm              # 生成的 PGM 地图（10m×10m）
├── test_map.yaml             # 地图元数据
├── run_phase1_test.sh        # 一键启动脚本（交互式）
└── verify_phase1.sh          # 自动验证脚本（CI 适用）
```

---

## 3. 组件详解

### 3.1 generate_map.py — 地图生成器

生成一个 200×200 像素的 PGM 灰度图，分辨率 0.05 m/pixel = 10m × 10m。

**地图结构：**
- 外墙：4 像素厚边界
- 内部障碍物：10 个模拟办公室隔间/柱子的方块
- 自由空间值：254（白色），障碍物值：0（黑色）

```bash
# 生成地图（从 HOST 执行，文件自动在容器内可用）
python3 scripts/test/generate_map.py
```

**输出文件：**
- `scripts/test/test_map.pgm` — PGM 二进制灰度图
- `scripts/test/test_map.yaml` — ROS map_server 元数据

### 3.2 static_tf_broadcaster.py — 静态 TF 广播器

发布 `map → odom` 的 identity 变换（`/tf_static` topic），模拟 VSLAM 未运行时的坐标系关系。

```python
# 核心逻辑：map → odom (平移=0, 旋转=单位四元数)
t.header.frame_id = "map"
t.child_frame_id = "odom"
t.transform.rotation.w = 1.0  # identity
```

### 3.3 fake_odom_publisher.py — 仿真里程计

同时发布两样东西：
1. `nav_msgs/Odometry` 到 `/visual_slam/tracking/odometry`（匹配 Nav2 配置中的 odom_topic）
2. `odom → base_link` TF 变换（`/tf` topic）

发布频率：20 Hz。

**Phase 1 配置：** 机器人静止在原点 (0, 0, 0)，所有速度为零。

### 3.4 nav2_bringup.launch.py — Nav2 栈

启动 7 个 Nav2 生命周期节点，由 `lifecycle_manager` 自动激活：

| 节点 | 功能 | 插件 |
|------|------|------|
| `controller_server` | 路径跟踪 | `nav2_mppi_controller::MPPIController` |
| `planner_server` | 全局路径规划 | `nav2_smac_planner/SmacPlannerHybrid` |
| `behavior_server` | 恢复行为 | Spin, BackUp, DriveOnHeading, Wait |
| `bt_navigator` | 行为树执行 | `navigate_to_pose` |
| `waypoint_follower` | 多点导航 | `WaitAtWaypoint` |
| `velocity_smoother` | 速度平滑 | Open-loop |
| `lifecycle_manager` | 生命周期管理 | Auto-start 全部节点 |

---

## 4. 使用方法

### 4.1 前提条件

- Docker 容器已启动（`ros2-framework`）
- 工作空间已编译（`make build`）
- **重要**：在宿主机运行 RViz 前，先配置 DDS 跨容器通信（见下方 ⚠️）

### 4.1.1 ⚠️ 宿主机 DDS 配置（必须先执行）

FastDDS 默认使用共享内存（SHM）传输同一机器上的进程间数据。Docker 容器虽使用 `--net=host --ipc=host`，但 FastDDS 的 SHM 数据段在容器与宿主机之间不兼容，导致 **topic 列表可见但收不到数据**。

**每次在宿主机使用 RViz 前，先 source 以下脚本：**

```bash
# 在宿主机（非容器内）执行
source /home/jetson/workspaces/ros2_perception_nav_framework/scripts/test/setup_host_dds.sh
```

此脚本会：
1. 设置 `FASTRTPS_DEFAULT_PROFILES_FILE` 指向禁用 SHM 的 FastDDS 配置
2. 设置 `ROS_DOMAIN_ID=99`
3. 重启 `ros2 daemon` 以加载新传输配置

**验证配置是否生效：**

```bash
# 确认环境变量
echo $FASTRTPS_DEFAULT_PROFILES_FILE
# 应输出: /home/jetson/workspaces/ros2_perception_nav_framework/config/dds/fastdds.xml

# 确认能收到容器内数据
ros2 topic echo /tf --once
# 应输出 transform 数据(非超时)
```

容器端已在 [entrypoint.sh](../../docker/configs/entrypoint.sh) 中自动配置，无需手动操作。

### 4.2 一键启动（推荐）

```bash
# 进入容器
ros2-framework

# 在容器内执行
source /opt/ros/humble/setup.bash
source /workspaces/ros2_framework/install/setup.bash
bash /workspaces/ros2_framework/scripts/test/run_phase1_test.sh
```

脚本会依次启动：
1. `nav2_map_server`（加载 test_map.yaml）
2. `static_tf_broadcaster.py`（发布 map→odom）
3. `fake_odom_publisher.py`（发布 /odom + TF）
4. `nav2_bringup.launch.py`（完整的 Nav2 栈）

启动完成后显示生命周期状态和下一步操作指引。

### 4.3 自动验证（CI 适用）

```bash
bash /workspaces/ros2_framework/scripts/test/verify_phase1.sh
```

验证项目：
- 6 个 Nav2 生命周期节点全部 `active`
- `/map`、`/tf`、`/tf_static`、`/visual_slam/tracking/odometry` 话题正常发布
- `/plan`、`/cmd_vel`、`/global_costmap/costmap`、`/local_costmap/costmap` 话题存在

### 4.4 手动逐步启动

```bash
# Step 1: 地图服务器
ros2 run nav2_map_server map_server --ros-args \
    -p yaml_filename:=/workspaces/ros2_framework/scripts/test/test_map.yaml \
    -r __node:=map_server &
ros2 lifecycle set /map_server configure
ros2 lifecycle set /map_server activate

# Step 2: TF 广播器
python3 /workspaces/ros2_framework/scripts/test/static_tf_broadcaster.py &

# Step 3: 里程计
python3 /workspaces/ros2_framework/scripts/test/fake_odom_publisher.py &

# Step 4: Nav2 栈
ros2 launch /workspaces/ros2_framework/launch/navigation/nav2_bringup.launch.py \
    use_sim_time:=false \
    autostart:=true \
    map_topic:=/map \
    odom_topic:=/visual_slam/tracking/odometry
```

---

## 5. RViz 验证步骤

### 5.1 启动 RViz

**必须先配置 DDS（见 4.1.1 节），否则 RViz 收不到任何数据！**

```bash
# 1. 配置 DDS（每次新终端都要执行）
source /home/jetson/workspaces/ros2_perception_nav_framework/scripts/test/setup_host_dds.sh

# 2. 启动 RViz
rviz2
```

### 5.2 添加显示项

| 显示项 | Topic | 用途 |
|--------|-------|------|
| Map | `/map` | 查看静态地图 |
| Global Costmap | `/global_costmap/costmap` | 全局代价地图 |
| Local Costmap | `/local_costmap/costmap` | 局部代价地图（滚动窗口） |
| Path | `/plan` | 规划路径 |
| TF | — | 坐标系可视化 |

### 5.3 发送导航目标

1. 在 RViz 工具栏选择 **"2D Goal Pose"** 工具
2. 在地图上点击目标位置并拖拽设定朝向
3. 观察：
   - `/plan` 中应出现绿色规划路径（Smac Hybrid-A* 生成）
   - `/cmd_vel` 应有速度指令发布
   - MPPI 可视化轨迹（如已启用）

### 5.4 命令行验证

```bash
# 查看规划路径
ros2 topic echo /plan

# 查看速度指令
ros2 topic echo /cmd_vel

# 查看全局代价地图更新
ros2 topic echo /global_costmap/costmap --once

# 查看完整 TF 树
ros2 run tf2_tools view_frames
```

---

## 6. 已知问题与修复

### 6.1 Docker 跨容器 DDS 通信（已修复）

**问题：** 宿主机 `ros2 topic list` 能看到容器内的话题，但 `ros2 topic echo` 和 RViz 收不到任何数据。

**根因：** FastDDS 默认优先使用 Shared Memory Transport (SHM) 进行同主机进程间通信。Docker 容器即使使用 `--net=host --ipc=host`，FastDDS 的 SHM 数据段在容器与宿主机之间不兼容。Discovery（SPDP）走 multicast UDP 不受影响，因此 topic 列表可见；但实际数据传输走 SHM 失败。

**修复方案：**

1. **容器端**（[entrypoint.sh](../../docker/configs/entrypoint.sh) 自动配置）：设置 `FASTRTPS_DEFAULT_PROFILES_FILE` 指向禁用 SHM 的 XML 配置
2. **宿主机端**（手动配置）：运行 `source scripts/test/setup_host_dds.sh`
3. **FastDDS 配置文件**：[config/dds/fastdds.xml](../../config/dds/fastdds.xml) — 禁用内置传输，强制 UDPv4

**技术细节：**

```xml
<!-- config/dds/fastdds.xml 关键配置 -->
<participant profile_name="default_udp_only" is_default_profile="true">
  <rtps>
    <useBuiltinTransports>false</useBuiltinTransports>  <!-- 禁用 SHM + UDPv6 -->
    <userTransports>
      <transport_id>UDPOnly</transport_id>               <!-- 仅 UDPv4 -->
    </userTransports>
  </rtps>
</participant>
```

### 6.2 bt_navigator.xml BackUp 端口名错误（已修复）

**问题：** bt_navigator 加载 BT XML 时报错：
```
Exception when loading BT: Possible typo? In the XML, you tried to remap port 
"speed" in node [BackUp / BackUp], but the manifest of this node does not 
contain a port with this name.
```

**根因：** Isaac ROS 3.2 / Nav2 Humble 中 `BackUp` BT 节点的端口名为 `backup_speed` 和 `backup_dist`，而非 `speed` 和 `back_dist`。

**修复：** [bt_navigator.xml](../../config/nav2/bt_navigator.xml) 中：
```xml
<!-- 修复前 -->
<BackUp back_dist="0.15" speed="0.025"/>

<!-- 修复后 -->
<BackUp backup_dist="0.15" backup_speed="0.025"/>
```

此修复与本 Phase 1 测试一同提交。

### 6.2 局部代价地图无障碍物

局部代价地图配置了 `voxel_layer`（依赖深度相机点云 `/camera/depth/points`），Phase 1 没有深度相机，因此局部代价地图为空。这不影响全局路径规划，但局部避障不会触发。Phase 2 将添加仿真 `/scan` 来测试 AMCL + 完整局部代价地图。

---

## 7. 故障排查

### 7.1 部分节点 inactive（启动不久后检查）

**这是正常现象！** 在启动后立即检查时，部分节点可能显示 `inactive` 或 `-`（未配置）。

**根因：** Nav2 的 `lifecycle_manager` **按顺序**配置和激活节点，每个节点必须完成当前阶段才能进入下一阶段。瓶颈在于 `planner_server`：

```
lifecycle_manager 顺序:
  configure controller_server  →  1s
  configure planner_server     →  ~20s  ← Smac Hybrid-A* 计算查找表
  configure behavior_server    →  1s
  configure bt_navigator       →  1s
  configure waypoint_follower  →  1s
  configure velocity_smoother  →  1s
  activate ALL nodes           →  ~2s
                              ≈ 28s 总计
```

**SmacPlannerHybrid** 配置时预计算 20m × 20m 的启发式查找表（`lookup_table_size: 20.0`），这是 O(n²) 运算，在 Jetson ARM 上约需 20 秒。在此期间所有后续节点处于等待状态。

**正常状态时间线：**

| 时间 | controller | planner | behavior | bt | waypoint | smoother |
|------|-----------|---------|----------|-----|----------|----------|
| 0s | · | · | · | · | · | · |
| 3s | ○ (configured) | · | · | · | · | · |
| 25s | ✓ (active) | ○ | · | · | · | · |
| 30s | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |

> · = pending  ○ = configured/inactive  ✓ = active

**解决方案：** `run_phase1_test.sh` 和 `verify_phase1.sh` 已内置轮询等待逻辑（最长 60s），会自动等待所有节点变为 active 后才报告就绪。

```bash
# 如果手动检查时看到 inactive 节点，等待一会再检查
sleep 20
ros2 lifecycle get /controller_server  # 应该变为 active
```

### 7.2 /map 话题为空

```bash
# 确认 map_server 生命周期
ros2 lifecycle get /map_server
# 如果不是 active，手动激活：
ros2 lifecycle set /map_server configure
ros2 lifecycle set /map_server activate

# 检查 YAML 路径是否正确
cat /workspaces/ros2_framework/scripts/test/test_map.yaml
```

### 7.3 TF 变换不可用

```bash
# 检查 TF 发布节点
ros2 topic info /tf
ros2 topic info /tf_static

# 检查具体变换
ros2 run tf2_ros tf2_echo map odom
ros2 run tf2_ros tf2_echo odom base_link
```

### 7.4 无法规划路径

确认：
1. 地图已正确加载（RViz 中可见）
2. TF 树完整（map → odom → base_link）
3. `/goal_pose` action 可用：`ros2 action list | grep goal`
4. 查看 planner_server 日志：检查是否有规划失败的错误信息

---

## 8. 与 Phase 2 的衔接

Phase 2 将在本阶段基础上扩展：

1. **里程计模拟器升级** — 支持键盘控制或预设轨迹，发布非零速度
2. **仿真 /scan** — 从地图生成仿真激光扫描数据，用于 AMCL
3. **AMCL 定位** — 使用仿真 /scan 验证 AMCL 粒子滤波
4. **完整链路测试** — navigation_pipeline + control 端到端

Phase 2 需要额外创建的脚本：
- `scripts/test/odom_simulator.py` — 可运动的里程计模拟器
- `scripts/test/scan_simulator.py` — 仿真 /scan 发布器
- `scripts/test/run_phase2_test.sh` — Phase 2 一键启动脚本

---

## 9. 技术要点

### 9.1 为什么 odom topic 是 `/visual_slam/tracking/odometry`？

Nav2 配置 [nav2_params.yaml](../../config/nav2/nav2_params.yaml) 中 `bt_navigator` 和 `velocity_smoother` 的 `odom_topic` 均设置为 `/visual_slam/tracking/odometry`（Visual SLAM 的输出 topic）。我们在不修改核心配置的前提下，让仿真里程计直接发布到此 topic，实现了无缝替换。

### 9.2 为什么使用 nav2_bringup 而非 navigation_pipeline？

[navigation_pipeline.launch.py](../../launch/navigation/navigation_pipeline.launch.py) 硬编码了 3 阶段启动（Costmap Bridge → Nav2 → Control），且默认开启 `costmap_bridge`。对于静态地图测试，我们不需要 Nvblox 桥接，因此直接调用 `nav2_bringup.launch.py` 并传入正确的 `odom_topic` 参数更为灵活。

### 9.3 Smac Hybrid-A* 配置重点

- **运动模型：** `REEDS_SHEPP`（支持前进+后退，最小转弯半径 0.4m）
- **最大迭代次数：** 500,000
- **最大规划时间：** 5.0 秒
- **允许未知区域通行：** `true`

### 9.4 MPPI 配置重点

- **时间步：** 15 steps × 0.05s = 0.75s 前瞻窗口
- **采样批次：** 500 条轨迹
- **最大速度：** 0.5 m/s 线速度, 1.0 rad/s 角速度
- **6 个 Critics：** PathAlign, GoalCritic, PathAngle, Obstacles, GoalAngle, PreferForward
