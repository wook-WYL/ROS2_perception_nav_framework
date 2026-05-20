# GitHub 版本管理完整操作流程

> 科研项目 GitHub 管理 — 从初始化到协作发布的全流程

---

## 目录

1. [GitHub 仓库创建与初始化](#1-github-仓库创建与初始化)
2. [分支策略](#2-分支策略)
3. [日常开发流程](#3-日常开发流程)
4. [Commit 规范](#4-commit-规范)
5. [PR/MR 流程](#5-prmr-流程)
6. [Release 发布流程](#6-release-发布流程)
7. [多人协作规范](#7-多人协作规范)
8. [Issue 管理](#8-issue-管理)
9. [Git Submodule 管理](#9-git-submodule-管理)
10. [CI/CD 集成](#10-cicd-集成)
11. [Git 高级操作示例](#11-git-高级操作示例)
12. [安全注意事项](#12-安全注意事项)

---

## 1. GitHub 仓库创建与初始化

### 1.1 在 GitHub 上创建仓库

```bash
# 方式一：通过 gh CLI（推荐）
gh auth login
gh repo create ROS2-IsaacROS-Research-Framework \
  --description "模块化、GPU加速的ROS2+Isaac ROS科研机器人感知导航框架" \
  --public \
  --license MIT

# 方式二：在 github.com 上手动创建，然后推送到远程
```

### 1.2 初始化本地仓库并首次推送

```bash
cd /home/jetson/workspaces/ros2_perception_nav_framework

# 如果尚未初始化 git
git init
git checkout -b main

# 配置用户信息（如未配置）
git config user.name "Your Name"
git config user.email "your.email@example.com"

# 添加所有文件（.gitignore 已配置好排除项）
git add .
git status                          # 检查哪些文件将被提交

# 首次提交
git commit -m "feat: 初始化 ROS2 Humble + Isaac ROS 科研机器人框架

- 模块化工作空间：感知、导航、控制、驱动分层
- Docker 多服务编排 + GPU 加速
- Isaac ROS Visual SLAM + Nvblox 集成
- Nav2 MPPI 控制器配置
- 三级 Launch 层级：系统→模块→组件
- 完整中英文文档 + Mermaid 架构图"

# 关联远程仓库并推送
git remote add origin git@github.com:<your-org>/ROS2-IsaacROS-Research-Framework.git
git branch -M main
git push -u origin main
```

### 1.3 添加 Topics 和 About

在 GitHub 仓库页面 Settings → General：
- **Description**: 模块化 GPU 加速 ROS2 Humble + Isaac ROS 科研机器人感知导航框架
- **Topics**: `ros2`, `isaac-ros`, `robotics`, `slam`, `navigation`, `jetson`, `docker`, `cuda`, `nvblox`, `nav2`
- **Website**: （如有项目主页）

---

## 2. 分支策略

### 2.1 分支模型（Git Flow 简化版）

```mermaid
gitGraph
    commit id: "初始提交"
    branch develop
    checkout develop
    commit id: "开发集成"
    branch feat/vslam-tuning
    checkout feat/vslam-tuning
    commit id: "VSLAM参数调优"
    commit id: "回环检测优化"
    checkout develop
    merge feat/vslam-tuning
    branch feat/nav2-mppi
    checkout feat/nav2-mppi
    commit id: "MPPI参数配置"
    checkout develop
    merge feat/nav2-mppi
    checkout main
    merge develop tag: "v0.1.0"
    branch hotfix/dds-config
    checkout hotfix/dds-config
    commit id: "修复DDS发现失败"
    checkout main
    merge hotfix/dds-config
    checkout develop
    merge hotfix/dds-config
```

### 2.2 分支命名规范

| 分支类型 | 命名格式 | 示例 | 说明 |
|---|---|---|---|
| 主线 | `main` | `main` | 稳定发布版本，只通过 PR/MR 合并 |
| 开发线 | `develop` | `develop` | 集成测试，日常开发合入目标 |
| 功能分支 | `feat/<name>` | `feat/vslam-loop-closure` | 新功能开发 |
| 修复分支 | `fix/<name>` | `fix/dds-discovery-timeout` | Bug 修复 |
| 实验分支 | `exp/<name>` | `exp/rl-navigation` | 实验性工作，可能被丢弃 |
| 发布分支 | `release/<version>` | `release/v0.2.0` | 发布准备 |
| 热修复 | `hotfix/<name>` | `hotfix/sensor-crash` | 紧急生产修复 |

### 2.3 分支保护规则（GitHub Settings → Branches）

对 `main` 分支设置：
- [x] Require a pull request before merging
- [x] Require approvals (≥1)
- [x] Require status checks to pass before merging
- [x] Require conversation resolution before merging
- [x] Do not allow bypassing the above settings

---

## 3. 日常开发流程

### 3.1 标准开发周期

```bash
# 1. 同步最新代码
git checkout develop
git pull origin develop

# 2. 创建功能分支
git checkout -b feat/my-feature

# 3. 开发（在容器内编译测试）
make build
ros2 launch visual_slam visual_slam_bringup.launch.py

# 4. 暂存变更（按逻辑单元，非全部文件）
git add src/perception/visual_slam/config/visual_slam_params.yaml
git add src/perception/visual_slam/launch/visual_slam_bringup.launch.py
git add docs/zh/system_overview.md

# 5. 提交
git commit -m "feat(vslam): 优化VSLAM回环检测灵敏度参数"

# 6. 拉取远程 develop 最新变更
git fetch origin develop
git rebase origin/develop         # 保持历史线性

# 7. 推送功能分支
git push -u origin feat/my-feature

# 8. 在 GitHub 上创建 PR（Pull Request）
gh pr create \
  --base develop \
  --head feat/my-feature \
  --title "feat(vslam): 优化VSLAM回环检测灵敏度参数" \
  --body "$(cat <<'EOF'
## 变更说明
- 调整 localization_sensitivity 从 0.12 到 0.08
- 增大 loop_match_minimum_response_fine 阈值

## 测试
- [x] 在 Jetson Orin NX 上测试通过
- [x] 回环检测成功率从 70% 提升到 90%
- [x] 不影响实时性（VIO 仍 30Hz）

## 关联 Issue
Closes #42
EOF
)"
```

### 3.2 同步上游变更到功能分支

```bash
# 方式一：rebase（推荐，保持历史线性）
git fetch origin
git rebase origin/develop
# 如有冲突，解决后：
git add <resolved-files>
git rebase --continue

# 方式二：merge
git fetch origin
git merge origin/develop
```

---

## 4. Commit 规范

### 4.1 Conventional Commits 格式

```
<type>(<scope>): <简短描述>

<详细说明>

<关联 Issue>
```

**Type 类型**:

| Type | 说明 | 示例 |
|---|---|---|
| `feat` | 新功能 | `feat(nvblox): 添加ESDF 2D切片发布` |
| `fix` | Bug 修复 | `fix(dds): 修复容器间DDS发现超时` |
| `docs` | 文档变更 | `docs: 生成中文版系统架构文档` |
| `refactor` | 代码重构 | `refactor(launch): 将launch分层为三级结构` |
| `perf` | 性能优化 | `perf(vslam): 减少GPU显存占用` |
| `test` | 测试相关 | `test(controller): 添加MPPI单元测试` |
| `build` | 构建系统 | `build: 添加ccache CUDA编译器加速` |
| `ci` | CI/CD | `ci: 添加GitHub Actions编译检查` |
| `chore` | 杂项 | `chore: 更新.gitignore` |

**Scope 范围**:

| Scope | 涉及模块 |
|---|---|
| `vslam` | Visual SLAM |
| `nvblox` | Nvblox 3D 重建 |
| `nav2` | 导航栈 |
| `launch` | 启动文件 |
| `docker` | Docker 配置 |
| `dds` | DDS/通信 |
| `config` | 参数配置 |
| `docs` | 文档 |
| `ci` | CI/CD |

### 4.2 Commit 示例

```bash
# 好的 Commit
git commit -m "feat(vslam): 支持运行时切换回环检测开关

- 添加 enable_loop_closure launch 参数
- 默认值保持 true 以保证兼容性
- 更新中英文文档

Closes #23"

# 不好的 Commit（应该避免）
git commit -m "fix stuff"
git commit -m "wip"
git commit -am "update"  # 提交所有修改但无描述
```

---

## 5. PR/MR 流程

### 5.1 PR 模板

在 `.github/PULL_REQUEST_TEMPLATE.md` 创建：

```markdown
## 变更说明
<!-- 简述做了什么，为什么这样做 -->

## 变更类型
- [ ] 新功能 (feat)
- [ ] Bug 修复 (fix)
- [ ] 文档更新 (docs)
- [ ] 重构 (refactor)
- [ ] 性能优化 (perf)
- [ ] 其他

## 测试
- [ ] 在 Jetson Orin NX 上编译通过
- [ ] 相关模块功能测试通过
- [ ] 不影响其他模块正常运行
- [ ] 文档已同步更新

## 关联 Issue
<!-- 如 Closes #42 -->

## 截图/日志（如适用）
```

### 5.2 Code Review 检查清单

Reviewer 需确认：

- [ ] 代码符合项目编码规范（snake_case、无硬编码参数）
- [ ] 新增包遵循包结构模板
- [ ] 参数从 YAML 文件加载，不在代码中硬编码
- [ ] Launch 文件支持条件开关（IfCondition）
- [ ] 依赖声明完整（package.xml）
- [ ] 无修改第三方源码
- [ ] 跨模块影响已评估
- [ ] 文档已同步更新（英文 + 中文）

### 5.3 合并策略

```bash
# 推荐：Squash and Merge（保持 main/develop 历史干净）
# GitHub UI: Merge pull request → Squash and merge

# 或本地手动 squash
git checkout feat/my-feature
git rebase -i HEAD~5           # 将 5 个 commit 压缩为 1 个
git push --force-with-lease    # 强制推送功能分支
```

---

## 6. Release 发布流程

### 6.1 语义化版本

```
v<MAJOR>.<MINOR>.<PATCH>

MAJOR: 不兼容的 API 变更（如 robot_msgs 字段删除/重命名）
MINOR: 向后兼容的新功能（新增包、新增 topic）
PATCH: 向后兼容的 Bug 修复
```

### 6.2 发布步骤

```bash
# 1. 确保 develop 测试通过
git checkout develop
git pull origin develop
make build-clean && make test

# 2. 创建 release 分支
git checkout -b release/v0.2.0 develop

# 3. 更新版本号（package.xml、setup.py）
# 提交版本号变更
git commit -m "chore: bump version to v0.2.0"

# 4. 合并到 main
git checkout main
git merge --no-ff release/v0.2.0 -m "release: v0.2.0

## 新功能
- Visual SLAM 回环检测优化
- Nvblox ESDF 2D 切片发布
- 中文文档完整版

## 修复
- DDS 容器间发现超时问题"

# 5. 打 Tag
git tag -a v0.2.0 -m "v0.2.0 - Visual SLAM + Nvblox 稳定版本"

# 6. 推送
git push origin main
git push origin v0.2.0

# 7. 合并回 develop
git checkout develop
git merge --no-ff release/v0.2.0
git push origin develop

# 8. 删除 release 分支
git branch -d release/v0.2.0

# 9. 通过 gh CLI 创建 GitHub Release
gh release create v0.2.0 \
  --title "v0.2.0 — Visual SLAM + Nvblox 稳定版本" \
  --notes "$(cat <<'EOF'
## 新功能
- Visual SLAM 回环检测优化（成功率 70% → 90%）
- Nvblox ESDF 2D 切片发布（供 Nav2 使用）
- 中文文档完整版（11 篇）

## 修复
- DDS 容器间发现超时问题

## 已知问题
- 低纹理环境 VSLAM 偶尔丢失跟踪
EOF
)"
```

---

## 7. 多人协作规范

### 7.1 模块分工

| 模块 | 负责人 | 分支前缀 |
|---|---|---|
| Perception (VSLAM, Nvblox) | 研究员 A | `feat/vslam-*`, `feat/nvblox-*` |
| Navigation (Nav2, Planner) | 研究员 B | `feat/nav2-*`, `feat/planner-*` |
| Drivers & Control | 工程师 C | `feat/driver-*`, `feat/control-*` |
| Docker & CI/CD | 工程师 D | `feat/docker-*`, `ci/*` |
| 文档 | 所有人 | `docs/*` |

### 7.2 协作工作流

```bash
# 研究员 A：修改 VSLAM 参数
git checkout develop && git pull
git checkout -b feat/vslam-new-params
# ... 修改代码 ...
git add src/perception/visual_slam/config/visual_slam_params.yaml
git commit -m "feat(vslam): 优化参数适应室内环境"
git push -u origin feat/vslam-new-params
# → 在 GitHub 创建 PR，请求研究员 B Review

# 研究员 B：Review PR
gh pr checkout 45                # 获取 PR #45 到本地
make build && make test          # 验证编译+测试通过
# → 在 GitHub 上 Approve 或 Request Changes

# 研究员 A：合并后清理
git checkout develop && git pull
git branch -d feat/vslam-new-params
```

### 7.3 冲突解决

```bash
# 常见：两人同时修改了同一文件的相邻位置
git checkout develop && git pull
git checkout feat/my-change
git rebase develop

# 如果出现冲突：
# CONFLICT: src/navigation/nav2_bringup/config/nav2_params.yaml
# 手动编辑冲突文件，保留正确的内容
vim src/navigation/nav2_bringup/config/nav2_params.yaml
git add src/navigation/nav2_bringup/config/nav2_params.yaml
git rebase --continue

# 如果需要放弃 rebase：
# git rebase --abort
```

---

## 8. Issue 管理

### 8.1 Issue 模板

在 `.github/ISSUE_TEMPLATE/` 创建：

**Bug Report** (`bug_report.md`):
```markdown
---
name: Bug 报告
about: 报告一个 Bug
title: "[Bug] "
labels: bug
---

## 环境
- Jetson Orin NX
- ROS2 Humble
- 分支: develop
- Commit: <commit-hash>

## 复现步骤
1. 启动 visual-slam profile
2. 移动机器人到低光照区域
3. 观察到...

## 预期行为

## 实际行为

## 日志
<!-- 粘贴相关 ROS2 日志 -->

## 截图（如有）
```

**Feature Request** (`feature_request.md`):
```markdown
---
name: 功能请求
about: 建议新功能
title: "[Feature] "
labels: enhancement
---

## 背景与动机

## 建议方案

## 涉及模块
- [ ] perception
- [ ] navigation
- [ ] control
- [ ] drivers
- [ ] docker
- [ ] 其他

## 是否愿意贡献代码
```

### 8.2 Issue Labels

| Label | 颜色 | 用途 |
|---|---|---|
| `bug` | red | Bug 报告 |
| `enhancement` | blue | 功能请求 |
| `documentation` | green | 文档相关 |
| `perception` | purple | 感知模块 |
| `navigation` | orange | 导航模块 |
| `docker` | yellow | Docker 相关 |
| `good first issue` | teal | 新人友好 |
| `help wanted` | pink | 需要帮助 |
| `wontfix` | gray | 暂不处理 |

---

## 9. Git Submodule 管理

### 9.1 添加第三方依赖为 Submodule

```bash
# 添加 Isaac ROS Common
mkdir -p third_party
git submodule add \
  https://github.com/NVIDIA-ISAAC-ROS/isaac_ros_common.git \
  third_party/isaac_ros_common

# 锁定到指定分支
cd third_party/isaac_ros_common
git checkout release-3.2
cd ../..
git add third_party/isaac_ros_common
git commit -m "chore: 添加 isaac_ros_common submodule (release-3.2)"
```

### 9.2 克隆带 Submodule 的仓库

```bash
# 首次克隆
git clone --recurse-submodules git@github.com:<org>/ROS2-IsaacROS-Research-Framework.git

# 或在克隆后初始化
git clone git@github.com:<org>/ROS2-IsaacROS-Research-Framework.git
cd ROS2-IsaacROS-Research-Framework
git submodule update --init --recursive
```

### 9.3 更新 Submodule

```bash
# 更新所有 submodule 到最新远程
git submodule update --remote --recursive

# 提交 submodule 指针变更
git add third_party/isaac_ros_common
git commit -m "chore: 更新 isaac_ros_common 到 release-3.2.1"
```

---

## 10. CI/CD 集成

### 10.1 GitHub Actions 示例

创建 `.github/workflows/ci.yml`:

```yaml
name: CI - Framework Build & Test

on:
  push:
    branches: [main, develop]
  pull_request:
    branches: [main, develop]

jobs:
  lint:
    runs-on: ubuntu-22.04
    steps:
      - uses: actions/checkout@v4
      - name: Lint Python
        run: |
          pip install black flake8
          black --check --diff .
          flake8 src/ --max-line-length 100 --extend-ignore E203

  build-test:
    # 注意：完整 Isaac ROS 构建需要 Jetson GPU 环境
    # 此 CI 仅检查纯 Python 包的语法和 Dockerfile 有效性
    runs-on: ubuntu-22.04
    steps:
      - uses: actions/checkout@v4
      - name: Check Dockerfiles
        run: |
          docker run --rm -i hadolint/hadolint < docker/Dockerfile.base
          docker run --rm -i hadolint/hadolint < docker/Dockerfile.dev
      - name: Check package.xml validity
        run: |
          pip install lxml
          python3 -c "
          import glob, lxml.etree as ET
          for f in glob.glob('src/**/package.xml', recursive=True):
              ET.parse(f)
              print(f'  OK: {f}')
          "
```

### 10.2 自托管 Runner（Jetson）

对于需要 GPU 的完整测试，在 Jetson Orin NX 上部署自托管 Runner：

```bash
# 在 Jetson 上
cd /home/jetson/actions-runner
./config.sh --url https://github.com/<org>/ROS2-IsaacROS-Research-Framework \
  --token <YOUR_TOKEN> \
  --labels jetson-orin,gpu
./run.sh
```

---

## 11. Git 高级操作示例

### 11.1 撤销操作

```bash
# 撤销工作区修改（未暂存）
git restore src/perception/visual_slam/config/visual_slam_params.yaml

# 撤销暂存区
git restore --staged src/perception/visual_slam/config/visual_slam_params.yaml

# 修改最后一次 commit（未推送时）
git commit --amend -m "feat(vslam): 修正参数描述"

# 回退到指定 commit（保留工作区修改）
git reset --soft HEAD~3          # 回退 3 个 commit，保留修改在暂存区
git reset --mixed HEAD~3         # 回退 3 个 commit，保留修改在工作区（默认）
git reset --hard HEAD~3          # 回退 3 个 commit，丢弃所有修改（危险！）
```

### 11.2 查看历史

```bash
# 简洁日志
git log --oneline --graph --all --decorate -20

# 查看某个文件的修改历史
git log -p -- src/perception/visual_slam/config/visual_slam_params.yaml

# 查看某个人的提交
git log --author="Researcher A" --oneline

# 查看两个版本之间的差异
git diff v0.1.0..v0.2.0 -- src/perception/
git diff develop..feat/my-feature
```

### 11.3 Stash 暂存

```bash
# 暂存当前修改（切换分支前）
git stash push -m "WIP: VSLAM参数调优中"

# 列出所有 stash
git stash list

# 恢复最近一次 stash
git stash pop

# 恢复特定 stash
git stash apply stash@{1}

# 删除 stash
git stash drop stash@{1}
```

### 11.4 Cherry-pick

```bash
# 将特定 commit 应用到当前分支
git cherry-pick <commit-hash>

# 从其他分支挑选多个 commit
git cherry-pick <hash1> <hash2> <hash3>
```

### 11.5 Bisect（二分法定位 Bug）

```bash
# 启动 bisect
git bisect start
git bisect bad HEAD              # 当前版本有问题
git bisect good v0.1.0           # v0.1.0 没问题

# Git 自动 checkout 到中间版本
# 测试该版本...
make build
ros2 launch visual_slam visual_slam_bringup.launch.py
# 如果 Ok:
git bisect good
# 如果 Bad:
git bisect bad

# 重复直到定位到引入 Bug 的具体 commit
git bisect reset                 # 结束 bisect
```

---

## 12. 安全注意事项

### 12.1 敏感文件保护

```bash
# 确认 .gitignore 包含这些（已配置）
*.key
*.pem
.env
*.secret
credentials/
secrets/
docker/.env.local

# 如果误提交了敏感文件：
git filter-branch --force --index-filter \
  "git rm --cached --ignore-unmatch credentials/secret.key" \
  --prune-empty --tag-name-filter cat -- --all

# 或使用 BFG Repo-Cleaner（推荐）
# https://rtyley.github.io/bfg-repo-cleaner/
```

### 12.2 大文件管理

```bash
# 检查仓库中的大文件
git rev-list --objects --all | \
  git cat-file --batch-check='%(objecttype) %(objectname) %(objectsize) %(rest)' | \
  awk '/^blob/ {print $3, $4}' | sort -rn | head -10

# 安装 Git LFS 大文件支持
git lfs track "data/models/*.onnx"
git lfs track "data/models/*.engine"
git add .gitattributes

# 不要提交以下大文件到仓库：
# - ROS2 bag 文件（data/bags/* 已 gitignored）
# - Docker 镜像（通过 Dockerfile 重建）
# - 编译产物（build/ install/ log/ 已 gitignored）
```

### 12.3 签名提交

```bash
# 配置 GPG 签名
gpg --full-generate-key
git config --global user.signingkey <YOUR-KEY-ID>
git config --global commit.gpgsign true

# 签名 Tag
git tag -s v0.2.0 -m "v0.2.0 - 签名发布"
```

---

## 速查表

```bash
# ── 日常高频命令 ──
git status                          # 查看当前状态
git pull origin develop             # 拉取最新
git checkout -b feat/xxx            # 创建功能分支
git add <specific-files>            # 暂存指定文件（不要 git add -A）
git commit -m "type(scope): desc"   # 规范提交
git push -u origin feat/xxx         # 推送分支
gh pr create --base develop         # 创建 PR

# ── 代码审查 ──
gh pr list                          # 列出 PR
gh pr checkout 42                   # 检出 PR #42
gh pr review 42 --approve           # Approve PR
gh pr merge 42 --squash             # Squash 合并

# ── 维护 ──
git fetch --prune                   # 清理远程已删分支
git branch -d feat/xxx              # 删除本地分支
git gc --auto                       # 自动垃圾回收

# ── 版本发布 ──
git tag -a v0.2.0 -m "release note"
git push origin v0.2.0
gh release create v0.2.0
```
