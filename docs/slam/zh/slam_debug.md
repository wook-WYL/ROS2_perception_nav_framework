# Visual SLAM 调试指南

## 快速健康检查

```bash
export ROS_DOMAIN_ID=30

# 1. 相机是否在发布？
ros2 topic hz /camera/left_ir/image_raw

# 2. VSLAM 是否在运行？
ros2 topic hz /visual_slam/tracking/odometry

# 3. TF 是否正确？
ros2 run tf2_tools view_frames

# 4. 跟踪是否活跃？
ros2 topic echo /visual_slam/tracking/odometry | grep -A5 "pose:"
```

## 常见问题

### 1. 看不到 VSLAM Topic

**症状**：`ros2 topic list | grep visual_slam` 无输出。

**原因**：
- 主机与 Docker 的 ROS_DOMAIN_ID 不匹配
- VSLAM 容器未运行
- GPU 不可用（cuVSLAM 初始化失败）

**解决**：
```bash
# 检查 ROS_DOMAIN_ID
echo $ROS_DOMAIN_ID  # 应为 30

# 检查 Docker 容器
docker ps | grep ros2_vslam

# 检查容器内 GPU
docker exec ros2_vslam nvidia-smi
```

### 2. 无里程计输出

**症状**：`/visual_slam/tracking/odometry` topic 存在但 `ros2 topic echo` 无数据。

**原因**：
- VSLAM 未收到双目图像
- TF 链不完整（找不到 base_frame → 光轴坐标系）
- 相机图像未到达（编码/格式问题）
- GPU 显存耗尽

**解决**：
```bash
# 检查图像接收
ros2 topic hz /camera/left_ir/image_raw
ros2 topic hz /camera/right_ir/image_raw

# 检查 TF
ros2 run tf2_ros tf2_echo base_link camera_left_ir_optical_frame

# 查看 VSLAM 日志
docker logs ros2_vslam
```

### 3. 帧间隔告警

**症状**：`当前帧与上一帧间隔 [33.37ms] 超过阈值 [22.00ms]`

**解决**：
```yaml
# 在 VSLAM 参数或启动参数中：
image_jitter_threshold_ms: 35.0
```

### 4. TF 查找失败

**症状**：VSLAM 报错 "frame does not exist" 或 "extrapolation into the past"。

**原因**：
- 相机驱动未发布 TF（`publish_tf: false`）
- 静态 TF 未发布
- ROS_DOMAIN_ID 不匹配（主机 TF 在 Docker 中不可见）

**解决**：
```bash
# 验证相机 TF
ros2 run tf2_ros tf2_echo camera_link camera_left_ir_optical_frame

# 验证静态 TF
ros2 run tf2_ros tf2_echo base_link camera_link
```

### 5. 帧率偏低

**症状**：相机或里程计频率 < 30 Hz。

**原因**：
- USB 带宽饱和（彩色 + 深度 + 红外同时启用）
- CPU 降频
- 其他进程抢占 GPU

**解决**：
```bash
# 关闭不必要的流
ros2 launch camera_driver camera.launch.py \
    enable_color:=false \
    enable_depth:=false \
    enable_point_cloud:=false
```

## 调试命令速查

```bash
# 查看所有 VSLAM topic
ros2 topic list | grep visual_slam

# 实时查看里程计
ros2 topic echo /visual_slam/tracking/odometry

# 查看 VSLAM 状态
ros2 topic echo /visual_slam/status

# 查看图像帧率
ros2 topic hz /camera/left_ir/image_raw --window 10
ros2 topic hz /camera/right_ir/image_raw --window 10

# 查看 TF 树
ros2 run tf2_tools view_frames

# 查看特定变换
ros2 run tf2_ros tf2_echo odom base_link

# 监控 Docker 容器资源
docker stats ros2_vslam

# 获取 VSLAM 日志
docker logs ros2_vslam --tail 100

# 获取详细 VSLAM 日志文件
docker exec ros2_vslam cat /home/admin/.ros/log/$(ls -t /home/admin/.ros/log/ | head -1)/launch.log
```

## 重启流程

```bash
# 1. 停止 VSLAM
docker rm -f ros2_vslam

# 2. 停止相机
pkill -f orbbec_camera_node

# 3. 重启相机
export ROS_DOMAIN_ID=99
ros2 launch camera_driver camera.launch.py \
    enable_color:=false enable_depth:=false \
    enable_point_cloud:=false log_level:=none &

# 4. 等待相机就绪
sleep 8

# 5. 重启 VSLAM
./scripts/run_vslam_docker.sh
```
