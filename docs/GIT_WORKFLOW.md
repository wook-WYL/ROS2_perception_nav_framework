# Git Workflow Guide

> 小型团队（3–5 人）Git 协作规范与分支管理策略

---

## 1. Branch Strategy — Trunk-Based Development

本项目采用 **Trunk-Based Development**（主干开发），`main` 分支为唯一长期分支，所有开发通过短周期 feature 分支合并回 `main`。

```
main
  ├── feature/add-3d-lidar         (存活 < 3 天)
  ├── feature/optimize-mppi        (存活 < 3 天)
  ├── fix/nav2-costmap-empty       (存活 < 1 天)
  └── docs/update-slam-guide       (存活 < 1 天)
```

### 原则

- `main` 分支**始终可部署** — 任何时候 checkout 到 main，系统应能编译并启动
- feature 分支存活时间 ≤ 3 天 — 超过 3 天需要拆分或说明原因
- 每天从 `main` rebase 一次，避免合并时的大量冲突
- **禁止**直接向 `main` push — 所有变更通过 Pull Request 合并

---

## 2. Branch Naming Conventions

| 类型 | 前缀 | 示例 |
|------|------|------|
| 新功能 | `feature/` | `feature/add-gps-fusion` |
| Bug 修复 | `fix/` | `fix/tf-timeout-crash` |
| 文档更新 | `docs/` | `docs/update-startup-guide` |
| 重构 (不改变行为) | `refactor/` | `refactor/simplify-bridge-node` |
| 实验性分支 | `experiment/` | `experiment/rl-planner-v2` |
| 发布准备 | `release/` | `release/v0.2.0` |
| 紧急修复 | `hotfix/` | `hotfix/critical-safety-bug` |

### 命名规则

- 全部**小写**
- 单词用**短横线**分隔（kebab-case）
- 前缀后跟随简短描述（≤ 4 个单词）
- 分支名总长度 ≤ 50 字符

```
✅ feature/add-lidar-support
✅ fix/camera-timeout-on-boot
✅ docs/rewrite-navigation-guide

❌ feature/AddLidarSupport
❌ my-branch
❌ fix_bug
```

---

## 3. Commit Message Format — Conventional Commits

采用 [Conventional Commits](https://www.conventionalcommits.org/) 规范：

```
<type>(<scope>): <short description>

[optional body — what and why]

[optional footer — breaking changes, issue references]
```

### Type（类型）

| Type | 用途 | 示例 |
|------|------|------|
| `feat` | 新功能 | `feat(nav2): add MPPI obstacle critic` |
| `fix` | Bug 修复 | `fix(bridge): correct QoS durability mismatch` |
| `docs` | 文档更新 | `docs(slam): rewrite setup guide for Gemini 335L` |
| `refactor` | 重构（不改变行为） | `refactor(camera): extract IMU combiner node` |
| `test` | 添加/修改测试 | `test(controller): add unit test for PWM conversion` |
| `chore` | 构建 / 工具 / 杂项 | `chore(ci): add lint step to pre-commit` |
| `perf` | 性能优化 | `perf(vslam): reduce GPU memory by disabling mesh` |
| `style` | 代码风格（不影响逻辑） | `style: apply black formatting` |

### Scope（范围）

使用模块名或文件名（小写字母）：

| Scope | 对应模块 |
|-------|---------|
| `camera` | Camera driver |
| `vslam` | Visual SLAM |
| `nvblox` | Nvblox mapping |
| `nav2` | Nav2 navigation |
| `bridge` | Costmap bridge |
| `control` | Robot controller |
| `monitor` | System monitor |
| `docker` | Docker / compose |
| `launch` | Launch files |
| `config` | Configuration files |
| `docs` | Documentation |

### 规范示例

```bash
# 好 — 清晰、可追溯
git commit -m "feat(nav2): add Smac Hybrid-A* planner as default

Replaces Navfn with Smac Hybrid-A* for off-road navigation.
Supports REEDS_SHEPP motion model with reverse capability.

Closes #42"

git commit -m "fix(bridge): correct map QoS from VOLATILE to TRANSIENT_LOCAL

Nav2 static_layer requires TRANSIENT_LOCAL for late-joiner support.
Without this, global costmap remains empty after node restart."

git commit -m "docs(slam): rewrite setup guide for Gemini 335L camera

Updated ROS_DOMAIN_ID from 30 to 99.
Updated launch commands from python3 scripts to ros2 launch.
Added verification checklist."

# 不好
git commit -m "fix bug"
git commit -m "update docs"
git commit -m "WIP"
```

---

## 4. Pull Request Process

### 4.1 创建 PR

1. 从 `main` 创建 feature 分支
2. 开发 + 本地测试
3. 从 `main` rebase 到最新
4. Push 分支并创建 Pull Request

### 4.2 PR 标题

```
<type>(<scope>): <short description>
```

与 commit message 保持一致格式。

### 4.3 PR 描述模板

```markdown
## Summary
[一句话描述这个 PR 做了什么]

## Changes
- [变更点 1]
- [变更点 2]

## How to Test
1. [测试步骤 1]
2. [测试步骤 2]

## Checklist
- [ ] 代码已本地编译通过
- [ ] 系统启动后验证过核心 topic 正常
- [ ] 相关文档已同步更新
- [ ] 无新的编译 warning
```

### 4.4 Review 要求

- **至少 1 人 approve** 才能合并
- **文档类 PR**：至少 1 人 review
- **代码类 PR**：至少 1 人 review + 功能验证
- **关键模块**（navigation, perception）：至少 2 人 review
- Review 应在 24 小时内完成

### 4.5 Merge 策略

- **推荐**：**Squash Merge** — 将一个 PR 的所有 commit 压缩为一个有意义的 commit
- 保持 main 分支的 commit 历史干净
- 合并后删除 feature 分支

---

## 5. Release Tagging

采用 [Semantic Versioning](https://semver.org/)：

```
v<MAJOR>.<MINOR>.<PATCH>
```

| 位置 | 修改时机 | 示例 |
|------|---------|------|
| MAJOR | 不兼容的架构变更 | `v1.0.0 → v2.0.0` |
| MINOR | 新模块/新功能 | `v0.1.0 → v0.2.0` |
| PATCH | Bug 修复 / 小更新 | `v0.1.0 → v0.1.1` |

### 当前版本建议

```bash
# 当前项目处于 Navigation 稳定化阶段，建议从 v0.2.0 开始
git tag -a v0.2.0 -m "Navigation pipeline verified — Nav2 + MPPI + Nvblox bridge"
git push origin v0.2.0
```

---

## 6. 日常工作流

### 开始新的工作

```bash
# 1. 同步 main
git checkout main
git pull origin main

# 2. 创建 feature 分支
git checkout -b feature/my-task

# 3. 开发（频繁小 commit）
git add src/navigation/costmap_bridge/map_bridge.py
git commit -m "fix(bridge): add QoS durability override"

# 4. 每天 rebase 一次
git fetch origin main
git rebase origin/main

# 5. Push 分支
git push -u origin feature/my-task

# 6. 在 GitHub/GitLab 创建 PR
```

### Review 别人的 PR

```bash
# 1. Fetch PR 分支
git fetch origin pull/<PR_NUMBER>/head:pr-review-<PR_NUMBER>

# 2. Checkout 并测试
git checkout pr-review-<PR_NUMBER>
colcon build --packages-select <changed_package>

# 3. Review 代码
# 在 GitHub/GitLab PR 页面写 comment

# 4. Approve 或 Request Changes
```

---

## 7. 冲突解决

```bash
# 1. Rebase main 到 feature 分支
git checkout feature/my-task
git fetch origin main
git rebase origin/main

# 2. 如果有冲突 — 逐个文件解决
#   编辑冲突文件 → git add <file> → git rebase --continue

# 3. 如果冲突复杂 — 放弃 rebase 重来
git rebase --abort
# 改为 merge（仅最后一次提交用）
git merge origin/main

# 4. Force-push rebase 后的分支
git push --force-with-lease origin feature/my-task
```

### 冲突解决原则

- **优先保留最新实现** — 如果新旧代码功能相同，使用新的
- **不确定时找 PR 作者沟通** — 不要猜测意图
- **配置文件冲突** — 保留双方参数并加注释说明
- **Launch 文件冲突** — 确保 `system_bringup` 仍能启动全系统

---

## 8. 禁止的操作

| 禁止 | 原因 |
|------|------|
| `git push --force` 到 `main` | 破坏团队其他人的历史 |
| `git push --force` 到共享分支 | 同上 |
| 直接 commit 到 `main` | 绕过代码审查 |
| `git commit --amend` 已 push 的 commit | 破坏共享历史 |
| 提交大文件 (> 10 MB) | 使仓库膨胀 — 大数据放 `data/` 目录 |
| 提交编译产物 (build/, install/, .ccache/) | 已在 .gitignore 中 |
| 提交包含密码/密钥/Token 的文件 | 安全风险 |

---

## 9. .gitignore 检查清单

```gitignore
# 编译产物
build/
install/
log/
Log/
.ccache/

# Python
__pycache__/
*.pyc
*.pyo
*.egg-info/

# IDE
.vscode/
.idea/

# 环境变量
.env.local

# 运行时数据
data/bags/
data/logs/
data/maps/*.pgm
data/maps/*.yaml

# TF 调试输出
frames_*.gv
frames_*.pdf

# 系统文件
.DS_Store
*.swp
*.swo
```

---

## 10. CI/CD 集成点（建议）

```yaml
# .ci/pipeline.yml — 建议的最小 CI 检查
stages:
  - lint
  - build
  - test

lint:
  script:
    - colcon test --packages-select robot_msgs
    - python3 -m black --check src/
    - python3 -m flake8 src/

build:
  script:
    - colcon build --symlink-install

test:
  script:
    - colcon test --event-handlers console_direct+
    - colcon test-result --verbose
```

---

## 参考资料

- [Conventional Commits](https://www.conventionalcommits.org/)
- [Semantic Versioning](https://semver.org/)
- [Trunk-Based Development](https://trunkbaseddevelopment.com/)
- [GitHub Flow](https://docs.github.com/en/get-started/using-github/github-flow)
