# 长期稳定测试计划

**日期**：2026-05-20
**状态**：前置条件部分满足 — 可执行阶段 1

---

## 测试前置条件

| 条件 | 状态 |
|------|------|
| 相机驱动崩溃已修复（禁用 IMU） | ✅ 已完成 |
| 相机驱动重启并发布图像 | ✅ 已完成 |
| VSLAM 接收图像并生成 TF + 里程计 | ✅ 已完成 |
| Nvblox 接收深度图并生成占用栅格 | ✅ 已完成 |
| costmap_bridge 启动并发布 `/map` | ✅ 已完成 |
| Nav2 容器启动并使用正确配置 | ✅ 已完成（ros2_mapping 内） |
| 所有 Nav2 生命周期节点 ACTIVE | 🔶 需手动转换 |
| Global 和 Local costmap 发布中 | 🔶 global_costmap TF 查找问题 |

## 测试阶段

### 阶段 1：10 分钟稳定性测试

**目标**：验证基本运行稳定性

**监控指标**：

| 指标 | 目标值 | 检查间隔 |
|------|--------|---------|
| VSLAM 跟踪状态 | TRACKING，无丢失 | 30s |
| TF 速率（map→odom→base_link） | 30 Hz ±10% | 30s |
| Nvblox 占用栅格发布速率 | 5 Hz ±20% | 30s |
| costmap 发布速率 | 2 Hz | 30s |
| Nav2 生命周期状态 | ACTIVE（全部节点） | 60s |
| CPU | < 80% | 60s |
| RAM | < 8 GB | 60s |
| 温度 | < 80°C | 60s |

**通过标准**：
- 无崩溃
- 无跟踪丢失
- 无生命周期转换为 INACTIVE
- 所有 Topic 维持在预期速率（±20%）

### 阶段 2：30 分钟稳定性测试

**目标**：验证空闲负载下的中期稳定性

**额外指标**：

| 指标 | 目标值 |
|------|--------|
| 位姿漂移（总计） | < 0.5m（30 分钟内，静态机器人） |
| Nvblox 地图一致性 | 无撕裂或间隙 |
| Costmap 更新延迟 | < 200ms |
| DDS 消息丢失率 | < 0.1% |

**通过标准**：同阶段 1，外加：
- 位姿漂移在容差范围内
- 地图质量一致
- 无 DDS 发现丢失事件

### 阶段 3：1 小时耐力测试

**目标**：验证长期稳定性满足生产需求

**额外指标**：

| 指标 | 目标值 |
|------|--------|
| RAM 趋势 | 稳定（无持续增长 — 无内存泄漏） |
| CPU 趋势 | 稳定 |
| 温度趋势 | 稳定（无热节流） |
| 日志大小增长 | < 100 MB/小时 |
| Recovery 事件 | 0 次强制恢复 |

**通过标准**：同阶段 2，外加：
- 内存稳定（预热后增长 < 100 MB/小时）
- 无热节流事件
- 零崩溃或节点死亡

### 阶段 4：压力测试（可选）

**目标**：验证导航负载下的稳定性

**流程**：
1. 每 60 秒发送一个导航目标
2. 随机目标位置在 5m 半径内
3. 监控规划时间、控制延迟
4. 持续 30 分钟

**通过标准**：
- 95% 目标在容差范围内到达
- 无规划超时（>5s）
- 无控制器振荡

## 测试执行脚本

参见 `scripts/debug/long_run_test.sh`

## 监控命令

```bash
# 终端 1：系统资源
watch -n 5 'free -h && echo "---" && docker stats --no-stream ros2_mapping'

# 终端 2：TF 监控
ros2 run tf2_ros tf2_monitor --transforms map odom base_link

# 终端 3：Topic 速率监控
ros2 topic hz /visual_slam/tracking/odometry
ros2 topic hz /nvblox_node/static_occupancy_grid
ros2 topic hz /tf

# 终端 4：VSLAM 状态
ros2 topic echo /visual_slam/status

# 终端 5：日志监控
tail -f ~/.ros/log/latest/*.log | grep -E "ERROR|WARN|FATAL"
```

## 已知故障模式

| 故障 | 症状 | 检测方法 | 恢复措施 |
|------|------|---------|---------|
| 相机崩溃 | `/camera/*` Topic 停止 | Topic 速率降至 0 | 重启相机驱动 |
| VSLAM 跟踪丢失 | `/visual_slam/status` 显示 LOST | 状态 Topic | 等待重定位或重置 |
| Nvblox 队列溢出 | 控制台帧丢弃 | `print_queue_drops_to_console` | 降低深度速率或增大队列 |
| Nav2 生命周期超时 | 节点转换为 INACTIVE | lifecycle_manager 日志 | lifecycle_manager 自动重生 |
| OOM | 容器被 Kill | dmesg，容器退出 | 增大 Swap，降低 batch_size |
| DDS 发现丢失 | 节点互相不可见 | `ros2 node list` 为空 | 重启 ros2 daemon |
| TF 超时 | 规划器/控制器停滞 | Nav2 日志 | 检查 TF 源（VSLAM） |
| 相机 IMU 竞态崩溃 | SIGSEGV 堆栈跟踪 | 崩溃日志文件 | 使用 `enable_imu:=false` 重启 ✅ 已修复 |
