# AUDIT-003 verification

Created: 2027-01-01T21:35:00+08:00.
Toolchain: Flutter 3.44.7 on Windows.
All results are from this machine.
No emulator, phone, or CI run.

## Failing before the fix

| Finding | Test | Observed |
| --- | --- | --- |
| F-01 capture | `photo_sweep_race_test.dart` | captured file gone after the sweep |
| F-01 avatar | `photo_sweep_race_test.dart` | avatar file gone after the sweep |
| F-02 reader | `audit_003_fixes_test.dart` | returned `null` instead of throwing `TimeoutException` |
| F-02 capture | same | unhandled `TimeoutException` |
| F-03 | same | 3 map moves in one frame, expected 1 |
| F-04 | same | showed `thumb.jpg`, expected `full.jpg` |
| F-05 | same | unhandled `SqliteException: no such table: places` |

F-07 is a guard only, and it passed without a code change.

## After the changes

| Command | Result |
| --- | --- |
| `flutter analyze --no-pub` | No issues found |
| `flutter test --no-pub` | 475 passed, exit 0 |
| `dart format --set-exit-if-changed lib test` | 0 files changed |
| `flutter build apk --debug` | exit 0, neither unbundled PNG is in the APK |

The full suite and the build ran once, on the final tree, not after each phase commit.

## Limits

- The first CI run passed on `e64569a` (run 53153825009, 4m16s, Windows).
- The map, capture, and location fixes are not checked on a phone.

## Follow-up after external review (2027-01-01T22:45:00+08:00)

The review pointed out that skipping every file written this run would stop a restore from removing replaced photos.
F-01 now uses `PhotoStore.exclusive`, the same method as `build/phone-check-4`: a capture or avatar change and the sweep take turns.
The new race tests replace the earlier ones.

The first version of that lock hung widget tests on a trial merge, because its starting future belonged to the fake clock.
The chain now starts empty.

| Check | Result |
| --- | --- |
| Branch: `flutter analyze --no-pub` | No issues found |
| Branch: `flutter test --no-pub` | 475 passed, exit 0 |
| Trial merge with `build/phone-check-4`: analyze | No issues found |
| Trial merge with `build/phone-check-4`: full suite | 537 passed, 1 skipped, exit 0 |

The trial merge was made in a throwaway worktree and was not committed.
Its conflicts were resolved this way:

- `photo_store.dart`: keep `restoreFolder`, and take this branch's comment on `exclusive`.
- `pubspec.yaml`: keep `assets/badges/` and `assets/postcards/`, and leave `assets/maya/body.png` out.
