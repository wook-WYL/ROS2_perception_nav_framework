# DDS 通信分析

**日期**：2026-05-20
**RMW 实现**：FastDDS (rmw_fastrtps_cpp)
**域 ID**：99

---

## 当前配置

### FastDDS XML 配置 (`config/environment/fastdds.xml`)

```xml
<participant profile_name="default_participant" is_default_profile="true">
  <rtps>
    <builtin>
      <initialPeersList>
        <locator><udpv4><address>127.0.0.1</address></udpv4></locator>
      </initialPeersList>
      <discovery_config>
        <simpleEDP>
          <PUBWRITER_SUBREADER>true</PUBWRITER_SUBREADER>
          <PUBREADER_SUBWRITER>true</PUBREADER_SUBWRITER>
        </simpleEDP>
      </discovery_config>
      <metatrafficUnicastLocator>
        <locator><udpv4><address>127.0.0.1</address></udpv4></locator>
      </metatrafficUnicastLocator>
    </builtin>
    <useBuiltinTransports>false</useBuiltinTransports>
  </rtps>
</participant>
```

## 已识别的问题

### 问题 1：节点发现失败（严重）🔶

**症状**：
- `ros2 node list` 在容器内和宿主机均返回空
- `ros2 node info /mapping_pipeline_container` 报告 "Unable to find node"
- 但 `ros2 topic list` 正确显示所有 70+ 个 Topic
- `/visual_slam/tracking/odometry` 正确显示 1 个发布者、2 个订阅者
- **关键发现**：所有生命周期 Service（如 `/planner_server/change_state`）均可通过 DDS 发现和调用

**根因假设**：
1. Isaac ROS Visual SLAM + Nvblox 作为**组件**加载在 `component_container_mt` 内部
2. ComponentContainer 对加载的组件使用进程内通信
3. 组件未创建自己的 DDS Participant 时，节点发现信息（Participant 级元数据）不通过 Simple Discovery Protocol (SDP) 广播
4. 宿主机 ROS2 daemon 使用 FastDDS，但只能通过 SEDP 发现 Topic/Writer/Reader，无法发现节点名称
5. Nav2 独立节点（非组件）的节点名也无法通过 `ros2 node list` 发现，但它们的 Service（如 `change_state`、`get_state`）可被发现——这说明问题出在 Participant 级的节点元数据广播

**影响**：
- 无法通过 `ros2 lifecycle` 命令监控节点生命周期
- 调试严重受限
- `ros2 daemon` 无法构建完整 ROS 图

**解决方案**：
```bash
# 方案 A（推荐）：切换到 CycloneDDS，该实现对组件发现支持更好
export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp

# 方案 B：继续使用 FastDDS，通过 service call 直接操作生命周期
ros2 service call /planner_server/change_state lifecycle_msgs/srv/ChangeState \
  "{transition: {id: 3, label: activate}}"
```

### 问题 2：初始对等端点仅限于本地回环

**配置**：`initialPeersList` 仅包含 `127.0.0.1`

**影响**：如果外部机器（远程 PC、第二台 Jetson）需要发现 ROS2 节点，则无法实现。发现流量仅停留在本地回环接口。

**修复方案**：多机部署时添加宿主机 IP：
```xml
<locator><udpv4><address>192.168.x.x</address></udpv4></locator>
```

### 问题 3：SHM 传输已禁用

SHM 被显式禁用（`<enabled>false</enabled>`），强制所有同主机通信通过 UDP 本地回环。

**影响**：同一主机上大消息（图像、点云）的延迟更高。

**修复方案**：单机部署时启用 SHM：
```xml
<transport_descriptor>
  <transport_id>SHMTransport</transport_id>
  <type>SHM</type>
  <enabled>true</enabled>
</transport_descriptor>
```

### 问题 4：跨容器发现通过宿主机网络正常工作 ✅

**正面发现**：因为容器使用 `--network host`，DDS 发现对跨容器的 Topic 正常工作。当前使用宿主机网络的单容器方案对于多容器操作是正确的。

### 问题 5：ROS2 Daemon 发现不一致

宿主机 ROS2 daemon 由之前的 `ros2` CLI 调用自动启动。如果 daemon 使用了与容器不同的 RMW 或域设置，宿主机命令可能看到不同的 ROS 图。

**验证发现**：宿主机上存在两个 daemon：
- `ros2-daemon --ros-domain-id 30` (宿主机默认)  
- `ros2-daemon --ros-domain-id 99` (手动启动)

**修复方案**：CLI 使用前始终设置环境变量：
```bash
export ROS_DOMAIN_ID=99
export RMW_IMPLEMENTATION=rmw_fastrtps_cpp
```

## 建议措施

1. **切换到 CycloneDDS** — 更好的 component_container 发现、更低延迟、更简洁的配置
2. **添加 CycloneDDS 配置文件**：
   ```xml
   <?xml version="1.0" encoding="UTF-8"?>
   <CycloneDDS xmlns="https://cdds.io/config">
     <Domain>
       <General>
         <NetworkInterfaceAddress>lo</NetworkInterfaceAddress>
         <AllowMulticast>false</AllowMulticast>
       </General>
       <Discovery>
         <ParticipantIndex>auto</ParticipantIndex>
         <Peers>
           <Peer address="localhost"/>
         </Peers>
       </Discovery>
       <SharedMemory>
         <Enable>true</Enable>
       </SharedMemory>
     </Domain>
   </CycloneDDS>
   ```

3. **在所有会话中统一 RMW** — 添加到 `.bashrc`：
   ```bash
   export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp
   export ROS_DOMAIN_ID=99
   ```

4. **切换后验证发现**：
   ```bash
   ros2 node list  # 应显示所有节点
   ros2 node info /mapping_pipeline_container
   ros2 lifecycle get /planner_server  # 应返回 current state
   ```
