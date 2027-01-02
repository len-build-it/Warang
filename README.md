<div align="center">

<img src="design/warang-maya.png" alt="Warang logo: a maya bird with a camera" width="120" />

# Warang

**A map of your own photos.**

*Warang* is an Aklanon word. It means to go out and explore.

[Website (mockup)](https://warang.onrender.com)

<img src="docs/readme/map.png" alt="The Warang map with photo pins on the Visayas" width="280" />

</div>

Take a photo.
Warang puts a pin on the map where you took it.
After some time, your map shows all the places you visited.

- No account.
- No feed.
- Your photos stay on your phone.

## Screens

| Take a photo | Open a pin | See your trips | Collect stamps |
|:---:|:---:|:---:|:---:|
| <img src="docs/readme/capture.png" alt="Save screen with a square photo, a place suggestion and a caption box" width="200" /> | <img src="docs/readme/moment.png" alt="A saved photo with its caption, place and date" width="200" /> | <img src="docs/readme/trips.png" alt="Trips screen with photo, place and day totals" width="200" /> | <img src="docs/readme/stamps.png" alt="Profile panel with totals and two place stamps" width="200" /> |

These screenshots use sample data.
The colour blocks take the place of real photos.

## What you can do

A **moment** is one saved photo with its place and date.

**Take a photo**

- Tap the camera button.
- The camera has zoom, flash and front or rear views.
- Photos are square. Drag the photo to adjust it before you save.
- You can save a photo when there is no GPS signal. Add its pin later.

**Use the map**

- Tap a pin to open the moment.
- Photos that are near each other show as one pin with a number.
- Filter the pins by place type, such as cafe or beach.
- Edit the caption, place or trip of a moment.
- If you delete a moment by mistake, tap Undo immediately.

**Make trips**

- Give a trip its start and end dates.
- Warang adds photos from those dates to the trip.
- If you delete a trip, you keep its photos.

**Find places**

- Search for places in the Philippines. This works without internet.
- Search your moments by caption, place name or place type.
- Get walking or driving directions to a place.

**Collect stamps**

- Visit places to get stamps.
- A stamp gets better when you visit more.
- There are no streaks and no countdowns.

**Back up your moments**

- In Settings, save all your photos and places as one file, for example to Google Drive.
- Restore the file on a new phone.
- A restore replaces what is on the phone. Warang asks you first.
- The file is not encrypted.

**Also in the app**

- Gala, a small maya bird, reacts when you touch it.
- The News tab has short travel notes.
- Light and dark themes.

## Status

Warang is in development.
There is no public download.
Android is the only supported platform.
Some checks on real phones are not complete.

Photo sharing is not in the app.

## Privacy

Warang has no account, no cloud sync and no tracking.
It reads your location only when necessary, and not in the background.
Android cloud backup is off for Warang data.
**If you lose your phone or remove the app, only a backup file can bring your moments back.**

Warang uses the internet for two things only:

| When | Who receives data | What they receive |
|---|---|---|
| The map loads a new area | OpenStreetMap | The map area you look at |
| You ask for directions | FOSSGIS (`routing.openstreetmap.de`) | Your location and the destination |

Without internet:

- Map areas that you saw before can still show.
- New map areas stay empty.
- Directions show a straight line, not a road route.

## Run the app

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install) and an Android phone or emulator.

1. Get the code.

   ```bash
   git clone https://github.com/len-build-it/Warang.git
   cd Warang
   ```

2. Get the packages.

   ```bash
   flutter pub get
   ```

3. Start the app.

   ```bash
   flutter run
   ```

Other commands:

| Task | Command |
|---|---|
| Run the tests | `flutter test` |
| Make an APK | `flutter build apk --release --split-per-abi` |
| Regenerate database code after a schema change | `dart run build_runner build --delete-conflicting-outputs` |

For most phones, install `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`.

## For developers

Warang uses Flutter, Riverpod, Drift (SQLite), `flutter_map` and `geolocator`.

| Folder | Contents |
|---|---|
| `lib/` | App code |
| `test/` | Tests |
| `assets/` | Fonts, images and the place database |
| `design/` | Logo and icon sources |
| `tool/` | Scripts that make the place database, art and screenshots |
| `site/` | Website mockup |
| `docs/` | Specifications, plans and test records |

Start with the [specification index](docs/SPEC_INDEX.md).

## Credits and license

Map and place data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), under the Open Database License.
Font licenses are in [`assets/fonts`](assets/fonts).

Warang does not have a license yet.
All rights are reserved.
