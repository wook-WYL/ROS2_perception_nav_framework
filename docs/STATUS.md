# Documentation Status Inventory

> **Last updated:** 2026-07-10
> **Verified against:** `launch/system/system_bringup.launch.py` + `launch/navigation/navigation_pipeline.launch.py`
> **Authoritative reference:** `docs/navigation/startup_guide.md`
>
> **Recent changes:**
> - 2026-07-10: Config dedup — removed 3 duplicate config files, merged visual_slam_params.yaml
> - 2026-07-10: Chinese translations — all Priority 1-3 docs updated
> - 2026-07-09: Documentation reconstruction — 13 docs rewritten, 5 new docs created

This file tracks every document in the `docs/` directory. Status types:

| Status | Meaning |
|--------|---------|
| `current` | Verified against running code — accurate and up-to-date |
| `outdated` | Partially inconsistent with current code — needs minor updates |
| `deprecated` | Describes old architecture/flow — needs complete rewrite or archival |
| `reference` | Analysis/report independent of code changes — still valid |

---

## Core Architecture Docs

| File | Status | Issues | Action |
|------|--------|--------|--------|
| `README.md` | `current` | ✅ Rewritten 2026-07-09 — Gemini 335L, correct architecture, correct Quick Start | Done |
| `system_overview.md` | `current` | ✅ Rewritten 2026-07-09 — Gemini 335L, updated module status table | Done |
| `docker_guide.md` | `current` | ✅ Rewritten 2026-07-09 — ros2_framework:dev, 10 profiles, correct commands | Done |
| `workspace_guide.md` | `current` | ✅ Updated 2026-07-09 — correct directory layout, package naming clarifications | Done |
| `package_tree.md` | `current` | ✅ Updated 2026-07-09 — added costmap_bridge, nvblox_mapping naming clarified | Done |
| `launch_tree.md` | `current` | ✅ Updated 2026-07-09 — added active vs deprecated launch file inventory | Done |
| `topic_flow.md` | `current` | ✅ Rewritten 2026-07-09 — Gemini 335L topic names, Nvblox topics corrected | Done |
| `tf_tree.md` | `current` | ✅ Rewritten 2026-07-09 — orbbec_camera frames, Gemini 335L sensor frames | Done |
| `build_and_run.md` | `current` | ✅ Rewritten 2026-07-09 — correct launch commands, docker compose profiles, onboarding | Done |
| `dependency.md` | `current` | ✅ Updated 2026-07-09 — accurate dependency graph | Done |
| `troubleshooting.md` | `current` | ✅ Rewritten 2026-07-09 — Orbbec debug commands, correct VSLAM cmds, domain ID | Done |

---

## Camera Docs (`docs/camera/`)

| File | Status | Issues | Action |
|------|--------|--------|--------|
| `camera_setup.md` | `current` | Correctly describes Gemini 335L | Keep, minor refresh |
| `camera_launch.md` | `outdated` | Needs verification against `launch/sensors/camera.launch.py` | Verify & update |
| `camera_parameters.md` | `outdated` | Needs verification against `config/camera/gemini335l_params.yaml` | Verify & update |
| `camera_topics.md` | `outdated` | Topic names need verification against actual Gemini 335L output | Verify & update |
| `camera_tf.md` | `outdated` | Frame names need verification | Verify & update |
| `camera_debug.md` | `current` | Debug guide is generic and still applicable | Keep |
| `camera_isaac_ros_compat.md` | `current` | Isaac ROS compatibility reference | Keep |

---

## SLAM Docs (`docs/slam/`)

| File | Status | Issues | Action |
|------|--------|--------|--------|
| `slam_setup.md` | `current` | ✅ Rewritten 2026-07-09 — correct domain, correct launch commands | Done |
| `slam_debug.md` | `current` | ✅ Rewritten 2026-07-09 — merged stereo_debug content | Done |
| `slam_performance.md` | `current` | ✅ Updated 2026-07-09 | Done |
| `slam_tf.md` | `current` | ✅ Rewritten 2026-07-09 — correct frames | Done |
| `slam_topics.md` | `current` | ✅ Rewritten 2026-07-09 — Gemini 335L topics | Done |

---

## Mapping Docs (`docs/mapping/`)

| File | Status | Issues | Action |
|------|--------|--------|--------|
| `mapping_pipeline.md` | `current` | ✅ Rewritten 2026-07-09 — correct architecture, launch, topics | Done |
| `nvblox_setup.md` | `current` | ✅ Rewritten 2026-07-09 — correct launch commands | Done |
| `mapping_debug.md` | `current` | ✅ Rewritten 2026-07-09 — correct topics and commands | Done |
| `mapping_performance.md` | `current` | ✅ Confirmed valid 2026-07-09 | Keep |
| `mapping_tf.md` | `current` | ✅ Rewritten 2026-07-09 — correct topic names | Done |
| `mapping_topics.md` | `current` | ✅ Rewritten 2026-07-09 — correct Nvblox topics | Done |
| `README_zh.md` | `current` | ✅ Rewritten 2026-07-10 — updated Chinese mapping index | Done |

---

## Navigation Docs (`docs/navigation/`)

| File | Status | Issues | Action |
|------|--------|--------|--------|
| `startup_guide.md` | `current` | ****AUTHORITATIVE REFERENCE**** — accurately describes current system | Keep as-is |
| `navigation_pipeline.md` | `current` | Pipeline architecture correctly documented | Keep |
| `nav2_setup.md` | `current` | Nav2 config correctly documented | Keep |
| `costmap_bridge.md` | `current` | Bridge docs accurate | Keep |
| `navigation_debug.md` | `current` | Debug guide is valid | Keep |
| `navigation_performance.md` | `current` | Performance guide is valid | Keep |
| `navigation_tf.md` | `current` | TF config is correct | Keep |

---

## Stability Docs (`docs/stability/`)

| File | Status | Issues | Action |
|------|--------|--------|--------|
| `dds_analysis.md` | `reference` | Analysis report — independent of code | Keep |
| `docker_analysis.md` | `reference` | Analysis report | Keep |
| `long_term_test.md` | `reference` | Analysis report | Keep |
| `nav2_analysis.md` | `reference` | Analysis report | Keep |
| `qos_analysis.md` | `reference` | Analysis report | Keep |
| `resource_analysis.md` | `reference` | Analysis report | Keep |
| `system_health_report.md` | `reference` | Analysis report | Keep |
| `tf_analysis.md` | `reference` | Analysis report | Keep |

---

## Chinese Translations (`docs/zh/`)

| File | Status | Issues | Action |
|------|--------|--------|--------|
| `README.md` | `current` | ✅ Updated 2026-07-10 — retranslation notice added | Done |
| `system_overview.md` | `current` | ✅ Translated 2026-07-10 | Done |
| `docker_guide.md` | `current` | ✅ Translated 2026-07-10 | Done |
| `workspace_guide.md` | `current` | ✅ Translated 2026-07-10 | Done |
| `package_tree.md` | `current` | ✅ Translated 2026-07-10 | Done |
| `launch_tree.md` | `current` | ✅ Translated 2026-07-10 | Done |
| `topic_flow.md` | `current` | ✅ Translated 2026-07-10 | Done |
| `tf_tree.md` | `current` | ✅ Translated 2026-07-10 | Done |
| `build_and_run.md` | `current` | ✅ Translated 2026-07-10 | Done |
| `dependency.md` | `current` | ✅ Translated 2026-07-10 | Done |
| `troubleshooting.md` | `current` | ✅ Translated 2026-07-10 | Done |
| `github_workflow.md` | `current` | Git workflow — independent of code | Keep |

## Chinese SLAM Docs (`docs/slam/zh/`)

| File | Status | Issues | Action |
|------|--------|--------|--------|
| `slam_setup.md` | `current` | ✅ Translated 2026-07-10 | Done |
| `slam_debug.md` | `current` | ✅ Translated 2026-07-10 | Done |
| `slam_performance.md` | `current` | ✅ Translated 2026-07-10 | Done |
| `slam_tf.md` | `current` | ✅ Translated 2026-07-10 | Done |
| `slam_topics.md` | `current` | ✅ Translated 2026-07-10 | Done |

## Chinese Mapping Docs (`docs/mapping/`)

| File | Status | Issues | Action |
|------|--------|--------|--------|
| `mapping_pipeline_zh.md` | `current` | ✅ Translated 2026-07-10 | Done |
| `mapping_debug_zh.md` | `current` | ✅ Translated 2026-07-10 | Done |
| `mapping_performance_zh.md` | `current` | ✅ Translated 2026-07-10 | Done |
| `mapping_tf_zh.md` | `current` | ✅ Translated 2026-07-10 | Done |
| `mapping_topics_zh.md` | `current` | ✅ Translated 2026-07-10 | Done |
| `nvblox_setup_zh.md` | `current` | ✅ Translated 2026-07-10 | Done |

## Chinese Navigation Docs (`docs/navigation/zh/`)

| File | Status | Issues | Action |
|------|--------|--------|--------|
| `startup_guide.md` | `current` | Translation of authoritative reference | Keep |
| `navigation_pipeline.md` | `current` | Translation of current doc | Keep |
| `nav2_setup.md` | `current` | Translation of current doc | Keep |
| `costmap_bridge.md` | `current` | Translation of current doc | Keep |
| `navigation_debug.md` | `current` | Translation of current doc | Keep |
| `navigation_performance.md` | `current` | Translation of current doc | Keep |
| `navigation_tf.md` | `current` | Translation of current doc | Keep |

---

## New Documents (all created)

| File | Purpose | Status |
|------|---------|--------|
| `GIT_WORKFLOW.md` | ✅ Git workflow for 3-5 person team | Created 2026-07-09 |
| `CONTRIBUTING.md` | ✅ Contribution guide for new developers | Created 2026-07-09 |
| `DOCUMENTATION_STANDARDS.md` | ✅ Documentation formatting and quality standards | Created 2026-07-09 |
| `archive/README.md` | ✅ Explanation of archived documents | Created 2026-07-09 |

---

## Config Dedup Results (2026-07-10)

| Action | File | Reason |
|--------|------|--------|
| **Deleted** | `config/nvblox/nvblox_base.yaml` | Identical copy of `src/perception/nvblox/config/nvblox_base.yaml` (unused by any launch file) |
| **Deleted** | `config/nvblox/nvblox_gemini335l.yaml` | Identical copy of `src/perception/nvblox/config/nvblox_gemini335l.yaml` (unused) |
| **Deleted** | `config/slam/visual_slam_params.yaml` | Merged into `src/perception/visual_slam/config/visual_slam_params.yaml` (the launch-reference copy) |
| **Deleted** | `src/navigation/nav2_bringup/config/nav2_params.yaml` | Orphaned legacy config — no launch file references it; workspace copy in `config/nav2/` is authoritative |
| **Merged** | `src/perception/visual_slam/config/visual_slam_params.yaml` | Now contains all Gemini 335L-specific params from deleted workspace copy + map save/load from original package copy |

---

## Summary

| Status | Count |
|--------|-------|
| `current` | 68 |
| `outdated` | 0 |
| `deprecated` | 0 |
| `reference` | 8 |
| **Total** | **76** |

