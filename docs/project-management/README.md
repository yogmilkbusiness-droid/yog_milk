# YOG MILK — Project Management Documentation System

Welcome to the permanent project management and engineering continuity hub for the **YOG MILK — B2B Dairy Ordering & Retailer Management Platform**.

This directory is the **single source of truth** for project status, architecture, requirement decisions, technical debt, task backlog, and chronological development history.

---

## 1. Reading Order for Every New Session

Before starting any task, read these documents in order:

1. [`README.md`](./README.md) — How this documentation system works.
2. [`MASTER_PROJECT_OVERVIEW.md`](./MASTER_PROJECT_OVERVIEW.md) — Permanent architecture, stack, apps, and business rules.
3. [`PROJECT_STATUS.md`](./PROJECT_STATUS.md) — Current phase, completed vs. in-progress modules, and next recommended task.
4. [`CURRENT_WORK.md`](./CURRENT_WORK.md) — Exact active task, substeps, blockers, and next action.
5. [`TASK_BACKLOG.md`](./TASK_BACKLOG.md) — Detailed task definitions (`YM-001`..`YM-024`).
6. [`BUSINESS_DECISIONS_AND_REQUIREMENT_CONFLICTS.md`](./BUSINESS_DECISIONS_AND_REQUIREMENT_CONFLICTS.md) — Resolved vs. open business rules.

---

## 2. How Project Progress Is Tracked

- **Source of Truth Hierarchy:** `MASTER_PROJECT_PLAN.pdf` (v2.0) -> `DEVELOPMENT/DECISIONS_LOG.md` -> `AGENTS.md` & `SHARED_DOCUMENTATION/` -> `docs/project-management/` -> `UI_UX_REFERENCES/`.
- **Task IDs (`YM-XXX`):** Every meaningful unit of work has a unique task ID in `TASK_BACKLOG.md`. When the user says `"Start Task YM-009"`, inspect the task definition, inspect the target files, implement, verify, and update the tracking docs.
- **No Unverified Completion:** A task or phase is never marked `COMPLETED` merely because a screen, table, or file exists. It requires verified wiring and passing build/test/security checks.

---

## 3. Mandatory Update Protocol After Completing a Task

After finishing any task:
1. Update `PROJECT_STATUS.md` (completed modules, next recommended task).
2. Update `CURRENT_WORK.md` (clear completed task, set next awaiting task).
3. Update `TASK_BACKLOG.md` (status of the completed `YM-XXX` task).
4. Append an entry to `DEVELOPMENT_LOG.md` (date, task ID, files, tests, results, issues).
5. Update `CHANGE_HISTORY.md` if architecture, schema, or scope changed.
6. Update `TECHNICAL_DEBT.md` or `BUSINESS_DECISIONS_AND_REQUIREMENT_CONFLICTS.md` if new debt or open decisions surfaced.
