# Verification: backup and restore (remediation Phase 2)

Created: 2026-12-26

Branch: `feat/backup-restore`, from `master` at `f7f9cb0`.

| Check | Environment | Result |
| --- | --- | --- |
| `flutter analyze` | Linux, Flutter 3.44.7 | No issues found |
| Full test suite, in four parts | Linux, Flutter 3.44.7 | 508 passed, 0 failed |
| Round trip into an empty library (`test/library_backup_test.dart`) | File databases | Profile, trips, places, moments, photo rows, paths, and file bytes are equal |
| Damaged, cut, incomplete, foreign, newer, and hostile archives | Same file | Each is refused, and every row and photo on the phone is unchanged |
| Failed file write and failed database write during a restore | Same file | The earlier library is unchanged and no new files stay |
| Backup made with database schema 3 | Same file | Restored through the normal migration |
| Archive opened by `unzip -t`, with and without ZIP64 records (`test/stored_zip_test.dart`) | Linux | Passed |
| Buttons, confirmation, cancel, and messages (`test/backup_flow_test.dart`) | Widget tests with a fake file picker | Passed |
| 3,000 photos, 1 GB (one manual run, test not kept) | Linux, debug mode | Backup 21 s, restore 16 s, memory below 310 MB |
| Kotlin file picker code | Compiled against the Android 15 framework classes | Compiles; it was not run |
| Screens, light, dark, and text size 2.0 | `tool/ux_screenshots_test.dart` | [backup](FEAT-001/backup/) and [backup-text2](FEAT-001/backup-text2/) |

## Not checked yet

- The Android build and the system file picker on a physical phone.
- Save to Google Drive, remove the app, install it again, and restore from Google Drive.
  Do this on a phone that holds no photos you want to keep.
