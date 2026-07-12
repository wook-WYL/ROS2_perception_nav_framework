---
status: current
last_verified: 2026-07-12
verified_against: scripts/test/odom_motion_simulator.py + scripts/test/scan_simulator.py + scripts/test/run_phase2_test.sh + scripts/test/verify_phase2.sh
---

# Phase 2: Nav2 + 仿真里程计 + AMCL 定位 + Control 全链路测试

> 在 Phase 1 静态地图基础上，添加仿真激光扫描、可运动里程计模拟、AMCL 粒子滤波定位，实现完整的"感知→定位→规划→控制"闭环仿真测试。

---

## 1. Phase 1 vs Phase 2 对比

| 维度 | Phase 1（静态） | Phase 2（动态） |
|------|----------------|----------------|
| TF `map→odom` | `static_tf_broadcaster`（identity） | **AMCL**（粒子滤波，动态修正） |
| TF `odom→base_link` | `fake_odom_publisher`（identity 静止） | **odom_motion_simulator**（cmd_vel 积分） |
| `/scan` | 无 | **scan_simulator**（PGM 射线投射，360 束） |
| 定位 | 假定机器人位于原点 | **AMCL**（粒子滤波，/amcl_pose） |
| 机器人运动 | 静止 | 响应 cmd_vel，里程计动态更新 |
| 控制链路 | 仅 Nav2 规划控制 | Nav2 + **control_bringup**（cmd_vel→电机指令） |

---

## 2. 架构概览

### 2.1 数据流

```mermaid
graph TB
    subgraph "仿真数据源 Phase 2"
        A[test_map.pgm] --> B[nav2_map_server]
        B --> M[/map]
        C[scan_simulator.py] --> S[/scan]
        D[odom_motion_simulator.py] --> O[/visual_slam/tracking/odometry]
        D --> T1[/tf: odom→base_link]
    end

    subgraph "AMCL 定位"
        M --> AM[AMCL<br/>粒子滤波]
        S --> AM
        O --> AM
        AM --> T2[/tf: map→odom<br/>动态修正]
        AM --> P[/amcl_pose]
    end

    subgraph "Nav2 导航栈"
        M --> GC[Global Costmap]
        T2 --> GC
        T1 --> GC
        GC --> PL[Planner: Smac Hybrid-A*]
        PL --> PA[/plan]
        PA --> CT[Controller: MPPI]
        CT --> CV[/cmd_vel]
    end

    subgraph "运动闭环"
        CV --> D
        CV --> RB[control_bringup<br/>cmd_vel→电机]
    end
```

### 2.2 TF 坐标树

```
map ──(AMCL 粒子滤波)──> odom ──(cmd_vel 积分)──> base_link
  ↑                         ↑
  /scan + /map 修正         /cmd_vel 驱动运动
```

### 2.3 文件清单（Phase 2 新增）

```
scripts/test/
├── odom_motion_simulator.py    # 可运动的差速里程计模拟器
├── scan_simulator.py           # PGM 射线投射激光扫描模拟器
├── run_phase2_test.sh          # Phase 2 一键启动脚本（6 阶段）
└── verify_phase2.sh            # Phase 2 自动验证脚本

config/dds/
└── fastdds.xml                 # FastDDS 跨容器通信配置（Phase 1 修复）
```

---

## 3. 新增组件详解

### 3.1 odom_motion_simulator.py — 运动里程计模拟器

**功能：** 订阅 `/cmd_vel`（Nav2 控制器的输出），用差速驱动运动学积分速度指令，发布动态里程计和 TF。

**与 Phase 1 fake_odom_publisher.py 的区别：**

| 特性 | fake_odom | odom_motion |
|------|-----------|-------------|
| 姿态 | 固定 (0,0,0) | cmd_vel 积分动态更新 |
| 速度 | 全 0 | 反映最新 cmd_vel |
| 运动学 | 无 | 差速驱动（圆弧/直线） |

**核心算法（差速驱动 Euler 积分）：**

```python
# 直线运动 (wz ≈ 0)
x += vx * dt * cos(yaw)
y += vx * dt * sin(yaw)

# 圆弧运动 (wz ≠ 0)
radius = vx / wz
x += radius * (sin(yaw + wz*dt) - sin(yaw))
y -= radius * (cos(yaw + wz*dt) - cos(yaw))
yaw += wz * dt
```

**发布频率：** 20 Hz（匹配 Nav2 控制器频率）

### 3.2 scan_simulator.py — 激光扫描模拟器

**功能：** 从机器人当前位姿（通过 TF 查询 `base_link` 在 `map` 帧中的位姿），对 PGM 静态地图做射线投射，生成仿真 `sensor_msgs/LaserScan`。

**扫描参数：**

| 参数 | 值 | 说明 |
|------|-----|------|
| angle_min / max | -π / +π | 360° 全向扫描 |
| angle_increment | π/180 ≈ 0.0175 rad | 1° 分辨率 = 361 束 |
| range_min / max | 0.2m / 12.0m | |
| publish_rate | 10 Hz | |
| noise | σ = 0.02m Gaussian | 模拟传感器噪声 |

**射线投射算法：** Bresenham 直线遍历，逐格检测障碍物：

```
从机器人位置 (wx, wy) 沿 angle 方向步进
  每步检测当前网格是否被占据 (val ≤ 65)
  遇到障碍物 → 计算世界坐标距离
  到达 range_max 无障碍 → 返回 range_max
```

**对 AMCL 的意义：** AMCL 使用 `/scan` 与 `/map` 做似然场匹配（likelihood_field），粒子权重越高的区域表示机器人越可能位于此处。

### 3.3 AMCL — 自适应蒙特卡洛定位

**启动命令（含 Isaac ROS 3.2 兼容修复）：**

```bash
ros2 run nav2_amcl amcl --ros-args \
    --params-file /workspaces/ros2_framework/config/nav2/nav2_params.yaml \
    -p "robot_model_type:=nav2_amcl::DifferentialMotionModel" \
    -r __node:=amcl
```

> **注意：** Isaac ROS 3.2 的 AMCL 插件 XML 缺少 `name` 属性，导致插件名不是标准的 `differential` 而是完整类路径 `nav2_amcl::DifferentialMotionModel`。通过 `-p` 参数覆盖。

**关键参数（来自 nav2_params.yaml）：**

| 参数 | 值 | 说明 |
|------|-----|------|
| `scan_topic` | `/scan` | 来自 scan_simulator |
| `laser_model_type` | `likelihood_field` | 似然场模型 |
| `max_particles` | 2000 | 最大粒子数 |
| `min_particles` | 500 | 最小粒子数 |
| `update_min_d` | 0.25m | 最小平移 0.25m 后更新 |
| `update_min_a` | 0.2 rad | 最小旋转 0.2rad 后更新 |

**初始位姿：** 通过 `/initialpose` topic 设置。Phase 2 脚本自动发布 `(0, 0, 0)` 作为初始估计（机器人实际起始位置即地图中心）。

---

## 4. 使用方法

### 4.1 前提条件

- Phase 1 环境已就绪（map_server、DDS 配置）
- Docker 容器运行中，工作空间已编译

### 4.2 一键启动（推荐）

```bash
# 在容器内执行
source /opt/ros/humble/setup.bash
source /workspaces/ros2_framework/install/setup.bash
bash /workspaces/ros2_framework/scripts/test/run_phase2_test.sh
```

**6 阶段启动流程：**

```
[1/6] nav2_map_server          ← 加载 PGM 地图
[2/6] odom_motion_simulator    ← 订阅 /cmd_vel，发布 /odom + TF
[3/6] scan_simulator           ← 射线投射，发布 /scan
[4/6] nav2_amcl                ← 粒子滤波定位，发布 map→odom TF
[5/6] nav2_bringup             ← planner + controller + BT + costmaps
[6/6] control_bringup          ← cmd_vel → 电机指令
```

### 4.3 自动验证

```bash
bash /workspaces/ros2_framework/scripts/test/verify_phase2.sh
```

### 4.4 RViz 验证步骤

```bash
# 宿主机：先配置 DDS
source /home/jetson/workspaces/ros2_perception_nav_framework/scripts/test/setup_host_dds.sh

# 启动 RViz
rviz2
```

**添加显示项：**

| 显示项 | Topic | 用途 |
|--------|-------|------|
| Map | `/map` | 静态地图 |
| Scan | `/scan` | 仿真激光扫描（应看到与墙壁匹配的圆形轮廓） |
| AMCL Particles | `/particle_cloud` | 粒子滤波粒子分布 |
| AMCL Pose | `/amcl_pose` | 定位估计位姿 |
| Global Costmap | `/global_costmap/costmap` | 全局代价地图 |
| Plan | `/plan` | 规划路径 |
| TF | — | map→odom→base_link |

**验证流程：**

1. **AMCL 定位验证：** 观察 `/particle_cloud` 是否收敛在机器人附近
2. **扫描验证：** 观察 `/scan` 是否与地图墙壁吻合
3. **发送导航目标：** 使用 "2D Goal Pose" 工具设置目标
4. **观察运动：** 机器人应在 RViz 中移动（odom 更新），路径实时重规划
5. **cmd_vel 验证：** `ros2 topic echo /cmd_vel` 确认控制器输出

---

## 5. 已知问题与修复

### 5.1 AMCL robot_model_type 参数不兼容（已修复）

**问题：** AMCL 配置时报错：
```
class differential with base class type nav2_amcl::MotionModel does not exist.
Declared types are nav2_amcl::DifferentialMotionModel nav2_amcl::OmniMotionModel
```

**根因：** Isaac ROS 3.2 的 AMCL 插件 XML (`/opt/ros/humble/share/nav2_amcl/plugins.xml`) 中 `<class>` 元素缺少 `name` 属性，导致插件名默认为完整类路径而非简写。

**修复：** 在启动 AMCL 时通过 `-p` 覆盖参数：
```bash
-p "robot_model_type:=nav2_amcl::DifferentialMotionModel"
```

### 5.2 局部代价地图无障碍物

与 Phase 1 相同，局部代价地图的 `voxel_layer` 依赖 `/camera/depth/points`，Phase 2 无真实深度相机。但由于 AMCL 提供了准确的 map→odom TF，全局代价地图和规划不受影响。局部避障功能受限，但不影响基本导航闭环测试。

---

## 6. 技术要点

### 6.1 仿真闭环

Phase 2 构成了完整的仿真控制闭环：

```
Nav2 Planner → /plan → Nav2 Controller → /cmd_vel
                                              ↓
                                     odom_motion_simulator
                                              ↓
                              /odom + odom→base_link TF
                                              ↓
                                      AMCL 预测步骤
                                              ↓
                              scan_simulator + AMCL 更新步骤
                                              ↓
                                     map→odom TF (修正)
                                              ↓
                               Global Costmap 更新 → Planner 重规划
```

### 6.2 AMCL 参数调优建议

- **粒子数：** 2000 max / 500 min — 适用于 10m×10m 的小地图
- **似然场模型：** `likelihood_field` — 比 beam model 更平滑，收敛更快
- **更新阈值：** 0.25m / 0.2rad — 适当降低计算频率
- **初始协方差：** (0.25, 0.25, 0.0685) — 约 0.5m 的位置不确定性

### 6.3 与真实部署的差异

| 组件 | Phase 2 仿真 | 真实部署 |
|------|-------------|---------|
| `/scan` | PGM 射线投射 | 激光雷达 / 深度相机 |
| 里程计 | cmd_vel 积分（无噪声） | VSLAM 或轮式里程计 |
| 地图 | 静态 PGM | Nvblox 动态更新 |
| 局部代价地图 | 空（无深度点云） | Voxel layer + 深度点云 |
