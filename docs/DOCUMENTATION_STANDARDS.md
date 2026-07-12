# Documentation Standards

> 项目文档编写规范与质量要求

---

## 1. 文件命名

| 规则 | 示例 |
|------|------|
| 全部小写 | `system_overview.md` ✅ `System_Overview.md` ❌ |
| 单词用下划线分隔 | `startup_guide.md` ✅ `startup-guide.md` ❌ |
| 描述性强 | `navigation_pipeline.md` ✅ `nav_doc.md` ❌ |
| 不使用中文文件名 | `system_overview.md` ✅ `系统概览.md` ❌ |
| 中文版本放 `zh/` 子目录 | `zh/system_overview.md` ✅ |

---

## 2. Frontmatter 规范

每个文档**必须**包含以下 frontmatter（Markdown 文件顶部的 YAML/属性块）：

```markdown
---
status: current | outdated | deprecated | reference
last_verified: YYYY-MM-DD
verified_against: <file path or description of what was checked>
---
```

### 示例

```markdown
---
status: current
last_verified: 2026-07-09
verified_against: launch/navigation/navigation_pipeline.launch.py + config/nav2/nav2_params.yaml
---

# Navigation Pipeline
...
```

### Status 定义

| Status | 含义 | 操作 |
|--------|------|------|
| `current` | 与代码 100% 一致 | 无 |
| `outdated` | 部分不一致 | 尽快更新 |
| `deprecated` | 大量过时 | 重写或归档 |
| `reference` | 分析报告、独立参考 | 保持原样 |

---

## 3. 文档结构

### 推荐模板

```markdown
---
status: current
last_verified: YYYY-MM-DD
verified_against: <reference>
---

# Document Title

> 一句话定位 — 这份文档是关于什么的

---

## 1. Section Name

Content...

### 1.1 Sub-section

Content...

## 2. Section Name

...
```

### 必须包含的元素

- **标题**（H1）：文档主题
- **引导语**（blockquote）：文档定位和适用场景
- **目录结构**：使用二级标题组织（`##`）
- **代码块**：指定语言（` ```bash `、` ```yaml `、` ```python `）
- **表格**：用于参数说明、对比、清单

---

## 4. 代码块规范

```bash
# 好 — 指定了语言，有上下文注释
# 启动全系统
cd /home/jetson/workspaces/ros2_perception_nav_framework
ros2 launch system system_bringup.launch.py

# 坏 — 没有指定语言
ros2 launch system system_bringup.launch.py
```

### 命令示例必须

- **能直接复制粘贴运行** — 不要在命令中包含 shell 提示符 `$` 或 `#`
- **包含必要的上下文** — 当前目录、前提条件
- **使用注释** — 解释每步在做什么

---

## 5. 表格规范

### 参数说明表

```markdown
| Argument | Default | Options | Description |
|----------|---------|---------|-------------|
| `robot_namespace` | `robot_0` | any | ROS2 namespace |
| `use_sim_time` | `false` | `true/false` | Use sim clock |
```

### 原则

- 表头用单数（`Argument` 不是 `Arguments`）
- 参数名用反引号（`` `robot_namespace` ``）
- 默认值用反引号（`` `true` ``）
- 选项用反引号分隔（`` `true/false` ``）

---

## 6. Mermaid 图表规范

```markdown
\```mermaid
graph TB
    A[Sensors] --> B[Perception]
    B --> C[Navigation]
    C --> D[Control]
\```
```

### 原则

- 优先使用 `graph TB`（上到下）
- 节点文本用方括号 `[Display Text]`
- Subgraph 用于分组（`subgraph NAME["Display Label"]`）
- 图表不宜过大 — 超过 20 个节点考虑拆分为两张图

---

## 7. 引用和链接

### 内部文档链接

```markdown
[启动指南](navigation/startup_guide.md)
[系统架构](system_overview.md)
[Git 工作流](GIT_WORKFLOW.md)
```

使用**相对路径**从当前文档位置引用。

### 外部链接

```markdown
[Nav2 Documentation](https://navigation.ros.org/)
[Isaac ROS](https://nvidia-isaac-ros.github.io/)
```

### Launch 文件和配置引用

```markdown
[system_bringup.launch.py](../launch/system/system_bringup.launch.py)
[nav2_params.yaml](../config/nav2/nav2_params.yaml)
[gemini335l_params.yaml](../config/camera/gemini335l_params.yaml)
```

---

## 8. 中文文档规范

### 翻译原则

- 与英文版保持**结构一致** — 相同的标题、相同的段落顺序
- 技术术语**保留英文** — VSLAM, TF, Topic, Launch file 不翻译
- YAML/code block **不翻译** — 注释可以翻译
- 每个中文文档**必须**注明对应的英文源文件和翻译日期

### 中文文档 frontmatter

```markdown
---
status: current
last_verified: 2026-07-09
verified_against: launch/system/system_bringup.launch.py
translated_from: docs/system_overview.md
translated_date: 2026-07-09
---
```

### 何时创建中文文档

- 核心架构文档（system_overview, startup_guide） — **必须翻译**
- 工具/调试文档 — **可选翻译**
- 分析报告（stability/） — **不需要翻译**

---

## 9. 文档更新检查清单

每次修改代码后，检查以下文档是否需要更新：

```
[ ] README.md — 架构图、Quick Start 命令有变化吗？
[ ] docs/navigation/startup_guide.md — 启动流程有变化吗？（最高优先级）
[ ] docs/launch_tree.md — Launch 层次有变化吗？
[ ] docs/topic_flow.md — Topic 名称/类型/QoS 有变化吗？
[ ] docs/tf_tree.md — TF 帧有变化吗？
[ ] docs/docker_guide.md — Docker 配置有变化吗？
[ ] docs/build_and_run.md — 编译/启动命令有变化吗？
[ ] docs/dependency.md — 依赖有变化吗？
[ ] docs/system_overview.md — 模块有变化吗？
[ ] docs/STATUS.md — 最后验证日期更新了吗？
```

---

## 10. 禁止事项

| 禁止 | 原因 |
|------|------|
| 创建没有 frontmatter 的文档 | 无法追踪文档状态 |
| 复制粘贴而不验证内容 | 导致文档与代码不一致 |
| 在文档中硬编码 ROS_DOMAIN_ID | 可能随环境改变 |
| 在文档中硬编码绝对路径 | 不同开发者路径不同 |
| 创建超过 500 行的单个文档 | 难以维护 |
| 一个文档描述多个不相关主题 | 难以查找 |
| 中英混合在同一段落 | 阅读体验差 |
| 使用截图代替可复制的命令 | 无法复制粘贴 |

---

## 11. 文档目录结构

```
docs/
├── README.md                    # 文档索引（必读）
├── STATUS.md                    # 文档状态清单
├── GIT_WORKFLOW.md             # Git 工作流规范
├── CONTRIBUTING.md             # 贡献指南
├── DOCUMENTATION_STANDARDS.md   # 本文档
│
├── system_overview.md          # 系统架构
├── docker_guide.md             # Docker 指南
├── workspace_guide.md          # 工作空间指南
├── package_tree.md             # 包依赖
├── launch_tree.md              # Launch 架构
├── topic_flow.md               # Topic 数据流
├── tf_tree.md                  # TF 坐标树
├── build_and_run.md            # 编译运行
├── dependency.md               # 依赖关系
├── troubleshooting.md          # 故障排查
│
├── camera/                     # 相机文档
├── slam/                       # SLAM 文档
├── mapping/                    # 建图文档
├── navigation/                 # 导航文档（最权威）
├── stability/                  # 稳定性分析
│
├── archive/                    # 归档文档（历史参考）
│
└── zh/                         # 中文翻译
    ├── slam/zh/
    ├── mapping/zh/
    └── navigation/zh/
```
