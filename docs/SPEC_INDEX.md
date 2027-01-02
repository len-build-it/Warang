# Specification index

Created: 2026-10-16T22:55:00+08:00
Updated: 2026-12-26T22:00:00+08:00

| Category | ID | Current path | Revision | Status | Replaces |
| --- | --- | --- | --- | --- | --- |
| Product architecture and history | - | [docs/IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md) | `dc407c5` | Historical authority for architecture, stack, data model, and commit protocol | - |
| Visual design | - | [docs/DESIGN_SPEC.md](DESIGN_SPEC.md) (pointer) | - | Replaced by FEAT-003 for appearance and motion; revision 1 archived at [docs/archive/DESIGN_SPEC-r1.md](archive/DESIGN_SPEC-r1.md) | - |
| Remediation | - | [docs/REMEDIATION_IMPLEMENTATION_PLAN.md](REMEDIATION_IMPLEMENTATION_PLAN.md) | `dc407c5` | Phase 2 (backup and restore) implemented on `feat/backup-restore`, phone check pending; active for `.travelbook`, sharing, map caching, and release; FEAT-001 completes its 4A, 4B (edit and location), 4C, and the Phase 6 settings item | - |
| Evidence | Remediation Phase 2 | [docs/evidence/REMEDIATION-phase-2-verification.md](evidence/REMEDIATION-phase-2-verification.md) | - | Host tests recorded; phone check pending | - |
| UI design update | - | [docs/archive/DESIGN_UPDATE_IMPLEMENTATION_PLAN.md](archive/DESIGN_UPDATE_IMPLEMENTATION_PLAN.md) | `dc407c5` | Complete (archived) | - |
| Feature | FEAT-001 | [docs/features/FEAT-001-user-flow-quality.md](features/FEAT-001-user-flow-quality.md) | 1 | Implemented | - |
| Plan | FEAT-001 | [docs/plans/FEAT-001-implementation.md](plans/FEAT-001-implementation.md) | 1 | Complete | - |
| Evidence | FEAT-001 | [docs/evidence/FEAT-001-verification.md](evidence/FEAT-001-verification.md) | - | Phases 1-7 recorded; device checks pending | - |
| Feature | FEAT-002 | [docs/features/FEAT-002-ponytail-cleanup.md](features/FEAT-002-ponytail-cleanup.md) | 1 | Implemented - physical-device checks pending | - |
| Plan | FEAT-002 | [docs/plans/FEAT-002-implementation.md](plans/FEAT-002-implementation.md) | 1 | Complete | - |
| Evidence | FEAT-002 | [docs/evidence/FEAT-002-verification.md](evidence/FEAT-002-verification.md) | - | Phases 1-4 recorded; device checks pending | - |
| Evidence | FEAT-003 | [docs/evidence/FEAT-003-verification.md](evidence/FEAT-003-verification.md) | - | Phases 1-10 recorded; device checks pending | - |
| Feature | FEAT-003 | [docs/features/FEAT-003-clay-keepsake-redesign.md](features/FEAT-003-clay-keepsake-redesign.md) | 3 | Implemented - revision 3 (keepsake shapes) on `feat/keepsake-stickers`, awaiting Len's review of the screens; physical-device checks and the layered maya art (D-2) pending; C11 removed under AUDIT-001 D-1 | DESIGN_SPEC.md revision 1 (appearance and motion) |
| Plan | FEAT-003 | [docs/plans/FEAT-003-implementation.md](plans/FEAT-003-implementation.md) | 1 | Complete | - |
| Research | RES-001 | [docs/research/RES-001-clay-motion-genz.md](research/RES-001-clay-motion-genz.md) | draft | Draft research for discussion; not approved; changes no behaviour | - |
| Feature | FEAT-004 | [docs/features/FEAT-004-places-search-stamps.md](features/FEAT-004-places-search-stamps.md) | 2 | Implemented - revision 2 (object-shaped stamps) on `feat/keepsake-stickers`; physical-device checks pending | Narrows the IMPLEMENTATION_PLAN gamification and `placeLabel` rules and the FEAT-003 badges non-goal |
| Plan | FEAT-004 | [docs/plans/FEAT-004-implementation.md](plans/FEAT-004-implementation.md) | 1 | Complete | - |
| Evidence | FEAT-004 | [docs/evidence/FEAT-004-verification.md](evidence/FEAT-004-verification.md) | - | Phases 0-8 recorded; physical-device checks pending | - |
| Research | RES-002 | [docs/research/RES-002-place-search-categories-progression.md](research/RES-002-place-search-categories-progression.md) | decided | Background research; recommendations accepted by Len 2026-11-23; behaviour lives in FEAT-004 | - |
| Plan | AUDIT-001 | [docs/plans/AUDIT-001-implementation.md](plans/AUDIT-001-implementation.md) | 1 | Complete | - |
| Audit report | AUDIT-001 | [docs/audits/AUDIT-001-code-quality-report.md](audits/AUDIT-001-code-quality-report.md) | Revision 2 (audits `7d6703f`) | Complete and re-verified by Gemini; 51 findings across 6 remediation batches (changes no app code) | - |
| Evidence | AUDIT-001 | [docs/evidence/AUDIT-001-verification.md](evidence/AUDIT-001-verification.md) | - | Phases 0-4, revision 2 review, and Gemini re-verification recorded; physical-device checks remain with Len | - |
| Plan | AUDIT-001 remediation | [docs/plans/AUDIT-001-remediation-implementation.md](plans/AUDIT-001-remediation-implementation.md) | 2 | Phases 1-6 complete; awaiting Independent verification | - |
| Feature | FEAT-006 | [docs/features/FEAT-006-living-maya.md](features/FEAT-006-living-maya.md) | 1 | Implemented (Phases 0-7 complete, merged via PR #2) | Extends FEAT-003 M1 and M3 |
| Plan | FEAT-006 | [docs/plans/FEAT-006-implementation.md](plans/FEAT-006-implementation.md) | 1 | Complete (Phases 0-7 committed and merged via PR #2) | - |
| Evidence | FEAT-006 | [docs/evidence/FEAT-006-verification.md](evidence/FEAT-006-verification.md) | - | Phases 0-7 recorded (including Len's physical-device profile APK check) | - |
| Research | RES-004 | [docs/research/RES-004-in-app-camera-instants.md](research/RES-004-in-app-camera-instants.md) | 1 | Background research feeding FEAT-008 | - |
| Feature | FEAT-008 | [docs/features/FEAT-008-in-app-camera.md](features/FEAT-008-in-app-camera.md) | 2 | Implemented - physical-device checks pending | Replaces `image_picker` as the primary capture path (fallback kept) |
| Plan | FEAT-008 | [docs/plans/FEAT-008-implementation.md](plans/FEAT-008-implementation.md) | 2 | Complete (host gates and goldens passed; on-phone checklist pending Len) | - |
| Evidence | FEAT-008 | [docs/evidence/FEAT-008-verification.md](evidence/FEAT-008-verification.md) | - | Phases 0-5 and post-merge viewfinder fix recorded; on-phone APK checklist pending Len | - |
| Research | RES-006 | [docs/research/RES-006-snap-format-and-growth.md](research/RES-006-snap-format-and-growth.md) | 1 | Background research feeding FEAT-009 (S-1 to S-7 decided) | - |
| Feature | FEAT-009 | [docs/features/FEAT-009-warang-snap-and-share.md](features/FEAT-009-warang-snap-and-share.md) | 2 | Approved - Part A (Phases 0-3) merged; Part A device stop pending | Amends FEAT-008 viewfinder/review and FEAT-003 sharing non-goal |
| Plan | FEAT-009 | [docs/plans/FEAT-009-implementation.md](plans/FEAT-009-implementation.md) | 2 | Approved - Phases 0-3 complete | - |
| Evidence | FEAT-009 | [docs/evidence/FEAT-009-verification.md](evidence/FEAT-009-verification.md) | - | In progress | - |
| Feature | FEAT-005 | [docs/features/FEAT-005-directions-to-a-place.md](features/FEAT-005-directions-to-a-place.md) | 1 | Approved - Phases 0-4 merged | Narrows IMPLEMENTATION_PLAN section 2 for online routing |
| Plan | FEAT-005 | [docs/plans/FEAT-005-implementation.md](plans/FEAT-005-implementation.md) | 1 | Approved - Phases 0-4 complete | - |
| Evidence | FEAT-005 | [docs/evidence/FEAT-005-verification.md](evidence/FEAT-005-verification.md) | - | Phases 0-4 recorded | - |
| Audit report | AUDIT-003 | [docs/audits/AUDIT-003-code-quality-report.md](audits/AUDIT-003-code-quality-report.md) | Revision 2 (audits `f7f9cb0`) | Approved for implementation | - |
| Plan | AUDIT-003 | [docs/plans/AUDIT-003-implementation.md](plans/AUDIT-003-implementation.md) | 1 | Complete on `fix/audit-003`, not merged | - |
| Evidence | AUDIT-003 | [docs/evidence/AUDIT-003-verification.md](evidence/AUDIT-003-verification.md) | - | Host and CI checks recorded; phone pending | - |
| Handoff | - | [HANDOFF.md](../HANDOFF.md) | - | Current | - |
