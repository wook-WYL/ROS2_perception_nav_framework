---
status: current
last_verified: 2026-07-09
translated_from: docs/mapping/mapping_pipeline.md
translated_date: 2026-07-09
---

# 建图模块文档 — 中文索引

> Nvblox + VSLAM 3D 建图管线的中文文档

---

## 文档列表

| 文档 | 内容 |
|------|------|
| [mapping_pipeline_zh.md](mapping_pipeline_zh.md) | 建图管线架构、数据流、启动方式 |
| [nvblox_setup_zh.md](nvblox_setup_zh.md) | Nvblox 搭建与参数配置 |
| [mapping_topics_zh.md](mapping_topics_zh.md) | Topic 完整列表 |
| [mapping_tf_zh.md](mapping_tf_zh.md) | TF 坐标变换要求 |
| [mapping_debug_zh.md](mapping_debug_zh.md) | 调试方法与常见问题 |
| [mapping_performance_zh.md](mapping_performance_zh.md) | 性能分析与优化建议 |

---

## 快速启动

```bash
# Docker 容器内 — 完整感知管线
ros2 launch perception perception_bringup.launch.py

# 或完整系统
ros2 launch system system_bringup.launch.py
```

## 相关文档

- [SLAM 文档](../slam/slam_setup.md)
- [Navigation 启动指南](../navigation/startup_guide.md)（官方权威指南）
- [系统架构](../system_overview.md)
