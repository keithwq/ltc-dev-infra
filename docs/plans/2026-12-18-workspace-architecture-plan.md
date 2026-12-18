# `d:\dev` Multi-Repository Workspace Architecture Reorganization Implementation Plan

> **For agentic workers:** Execute this plan **inline / natively** task-by-task. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Reorganize `d:\dev` from two tangled top-level folders (`ts`, `sanjia`) into a clean three-domain multi-repository architecture (`code/`, `research/`, `ops/`), decouple and repair the ML training toolchain in its own `code/train-workbench` repository with a working `uv` Python 3.12 `.venv`, isolate research datasets/holdouts/experiments in `research/mi1602-ltc-ml`, centralize environment/cloud-ops/archives in `ops/dev-infra`, and rewire all cross-repo sync/publish paths with 100% passing unit tests and Linux bundle builds.

**Spec:** `d:\dev\ops\dev-infra\docs\specs\2026-12-18-workspace-architecture-design.md`

## Tasks Overview
- [x] Task 1: Create Top-Level Skeleton & `ops/dev-infra` Repository
- [x] Task 2: Create `research/mi1602-ltc-ml` Repository & Enforce Holdout Isolation
- [x] Task 3: Relocate & Slim `code/ts` into a Pure Capture/Viewer & Inference Core Repository
- [x] Task 4: Build `code/train-workbench` Repository, Repair Python 3.12 `.venv`, & Add `publish_models.py`
- [x] Task 5: Relocate & Reconnect `code/sanjia` and Reserve `code/swj`
- [x] Task 6: Write Root Workspace Index (`d:\dev\README.md` & `AGENTS.md`) & End-to-End Verification
