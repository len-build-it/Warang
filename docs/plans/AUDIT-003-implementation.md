# AUDIT-003 implementation plan

Created: 2027-01-01T21:35:00+08:00.
Source: [AUDIT-003 report](../audits/AUDIT-003-code-quality-report.md), section 5, proposed decision.
Approval: 2027-01-01 Claude Code chat, Len: "Im satisfied with the report can you start implementing the plan".
Branch: `fix/audit-003` from `master` at `f7f9cb0`.
Never add a dependency.
Pushing the branch was approved on 2027-01-01, after implementation.

## Phases

- [x] Phase 0: commit the report and this plan.
- [x] Phase 1: reproduce F-01 with a failing test, then fix it.
- [x] Phase 2: fix F-02 to F-05 and guard F-07, each with a test.
- [x] Phase 3: CI running analyze and test (F-06). It is unproven until the branch is pushed.
- [x] Phase 4: the deletions that are safe today.
- [x] Phase 5: evidence and handoff.

## Deferred

These wait until the unmerged branches are merged or dropped, because they change the same files or their tests.

- The six uncalled repository methods, `PlaceBook.memory`, `categoryCounts`, `lockReadOnly`, the unused `byId` queries and parameters, the `AppMeta` keys, `MayaZone.localCenter`, `MayaRig`, and `lookToward`.
- Splitting large files, which the report says to do only alongside feature work.

## Not to be done

- Deleting `assets/Logo.png` or `design/warang-canvas.html` (kept by AUDIT-001 remediation D-2).
- Deleting `site/mockup-r2/design/` (kept as design sources by its README).
