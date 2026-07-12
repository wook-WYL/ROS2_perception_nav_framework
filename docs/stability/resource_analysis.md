# 资源占用分析

**日期**：2026-05-20
**平台**：Jetson Orin NX 16GB

---

## 当前资源快照

### 内存
```
总内存：     15 GB
已用内存：    5 GB (33%)
可用内存：    9 GB
Swap 总量：  15 GB
Swap 已用： 119 MB (<1%)
```

**评估**：内存健康。无 Swap 压力。当前负载下无 OOM 风险。

### 容器内存
```
ros2_mapping:  771 MB (5%) — component_container_mt + VSLAM + Nvblox + Nav2 + costmap_bridge
```

**评估**：完全在限制范围内。已包含 Nav2（约 200 MB），总计约 771 MB，仍有大量余量。

### CPU
```
容器 CPU：65%（满负载，包括 VSLAM + Nvblox + Nav2 + costmap_bridge）
主要进程分布：
  - component_container_mt (VSLAM + Nvblox)：~13% CPU
  - planner_server：~5% CPU
  - controller_server：~9% CPU
  - 其他 Nav2 节点：~1-3% 各
```

**评估**：满负载下 CPU 在可接受范围内。各组件预期占用：
- VSLAM：2-4 核心，50-80%（GPU 分担特征提取）
- Nvblox：1-2 核心，30-50%（TSDF 集成使用 GPU）
- Nav2：1-2 核心，20-40%（规划 + 控制）

**满负载总预期**：50-70% CPU — Jetson 完全可承受。

### GPU（Tegra 集成 GPU）
```
nvidia-smi：未找到运行中的进程（Tegra 不报告每进程 GPU 内存）
tegrastats：当前容器配置下不可用
```

**评估**：GPU 监控受限。Isaac ROS 使用 CUDA 进行：
- Visual SLAM：特征提取、匹配、位姿优化
- Nvblox：TSDF 射线投射、ESDF 计算、网格生成

集成 Tegra GPU 的显存与系统 RAM 共享。容器使用的 771 MB RAM 包含所有 GPU 分配。

### 磁盘
```
工作空间：/home/jetson/workspaces/ros2_perception_nav_framework
日志目录：28 个子目录（构建日志）
崩溃日志：Log/ 中 21 个文件
```

**评估**：日志轮转正常工作但崩溃日志累积。建议清理历史崩溃日志。

### 内核
```
dmesg --level=err,warn：无输出
```

**评估**：未检测到内核级硬件问题。无温度节流、USB 错误或内存损坏。

## 满负载资源预估

### 满系统负载（相机 + VSLAM + Nvblox + Nav2 + RViz）

| 资源 | 预估用量 | 可用 | 余量 |
|------|---------|------|------|
| RAM | 3-4 GB | 15 GB | 11 GB |
| Swap | 0 | 15 GB | 15 GB |
| CPU | 65-75% | 6 核心 | 25-35% |
| GPU（共享显存） | 2-4 GB | 15 GB | 11 GB |
| 磁盘（日志 + bag） | 5-20 GB/天 | 取决于磁盘容量 | — |

## 瓶颈分析

### 主要瓶颈：GPU 计算（共享显存带宽）
- Isaac ROS Visual SLAM 使用 GPU 进行立体特征提取
- Nvblox 使用 GPU 进行 TSDF/ESDF
- MPPI 控制器使用 GPU 进行轨迹采样
- 三者竞争 GPU 显存带宽

### 次要瓶颈：CPU 规划
- SmacHybrid 规划器，最大 500K 次迭代受 CPU 限制
- **实测**：planner_server 在高迭代次数下 CPU 使用率飙升至 54-74%
- 建议：限制为 100K 次迭代

### 第三瓶颈：图像 DDS 吞吐量
- 2 × 848×480 @ 30fps = 各约 24 MB/s（立体 IR 共 48 MB/s）
- 深度图：848×480 @ 30fps = 约 24 MB/s
- 点云：约 5-10 MB/s
- 总 DDS 吞吐量：约 80 MB/s — 在宿主机网络上的 FastDDS 能力范围内

## 实际运行观察

修复后的实际系统资源占用（相机 + VSLAM + Nvblox + costmap_bridge 运行中）：

| 指标 | 值 | 备注 |
|------|-----|------|
| 容器 CPU | 65% | 包含所有感知 + 导航组件 |
| 容器 RAM | 771 MB | 含 VSLAM + Nvblox + Nav2 |
| 容器进程数 | 218 | 主要是 component_container_mt 的线程 |
| VSLAM 跟踪延迟 | ~3ms 均值 | GPU 分担 |
| Nvblox 发布速率 | ~9.5 Hz | 超出预期 5 Hz |
| 系统 Topic 数 | 71 | 全部活跃 |

## 建议措施

### 立即执行
1. 启用 `tegrastats` 或 `jetson-stats` 进行 GPU 监控
2. 配置崩溃日志轮转（保留最近 10 个）
3. 长期运行时监控温度状态

### 短期计划
4. 使用 `cuda-memcheck` 或 NSight 分析每节点 GPU 显存使用
5. 添加资源监控节点（`system_monitor` 包已存在）
6. 为关键节点设置 CPU 亲和性（VSLAM 绑定核心 0-1，Nav2 绑定核心 2-3）

### 长期计划
7. 实现温度节流下的自适应质量降级
8. 考虑使用 Jetson 电源模式 `MAXN` 以获得持续性能
9. 添加 GPU 显存压力监控
