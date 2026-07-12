---
status: reference
last_verified: 2026-07-09
---

# Archived Documentation

> 历史文档归档 — 这些文件描述了早期开发阶段，仅供历史参考。

---

## 归档文件列表

| File | Archived | Reason | Replaced By |
|------|----------|--------|-------------|
| `stereo_debug.md` | 2026-07-09 | Content merged into `docs/slam/slam_debug.md` | [slam_debug.md](../slam/slam_debug.md) |

---

## 为什么归档？

项目经历了 Camera → SLAM → Mapping → Navigation 四个开发阶段。每个阶段产出了大量文档。
进入 Navigation 稳定化阶段后，许多早期文档描述的启动流程、配置方式、Docker 镜像名等已经过时。

归档而非删除的原因：
1. **历史追溯** — 理解为什么某个设计决策被做出
2. **知识保留** — 可能包含仍有价值的技术分析
3. **回滚能力** — 如果新的文档方案被证明有问题

## 归档原则

- 只归档**描述过时系统行为**的文档
- 归档后，在原文档位置**不保留残留引用**
- 每个归档文件记录归档日期和替代文档
- 这些文档**不再维护**，可能包含错误的命令和配置

## 如何使用归档文档

如果你在阅读归档文档：
1. 首先查看当前文档（上方列表中的 "Replaced By" 链接）
2. 使用 [STATUS.md](../STATUS.md) 找到对应模块的最新文档
3. 归档文档中的命令和配置**不要执行** — 它们可能已经失效
