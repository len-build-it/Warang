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

- The CI workflow has never run.
- The map, capture, and location fixes are not checked on a phone.
