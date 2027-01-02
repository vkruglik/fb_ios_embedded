## 0.3.2

- **Fix for a crash after `SIMILAR TO`.** The process could crash with
  `SIGSEGV` in `operator delete` when a statement with `SIMILAR TO` was
  released: on detach, or when the statement cache was full. The Firebird
  libraries are now linked with their own static libc++ 13.0.1, as in the
  official macOS build, instead of the system one. All earlier releases are
  affected; `LIKE`, `CONTAINING` and `STARTING WITH` are not.
- **Firebird 5.0.5** (was 5.0.4). The on-disk structure is still 13.1 and ICU
  is still 71.1: databases created with earlier releases open as they are.
- The example has a "SIMILAR TO" button: press it, then "Detach", to check
  the engine for the crash above.

## 0.3.1

- **Fix for App Store and TestFlight builds.** ICU is loaded by an absolute
  path (`$FIREBIRD/lib/…`, build kit patch 0004). With 0.3.0 an app signed
  for distribution could not attach: "Could not find acceptable ICU
  library", because such a process may not `dlopen()` the relative path
  stock Firebird uses on Darwin. Development builds were not affected. The
  frameworks of this release are rebuilt with the patch; verified in a
  TestFlight build on iOS 27.2.1.
- README links are absolute GitHub URLs: the relative ones were broken in
  the API documentation on pub.dev.
- The example accepts fbdb 1.8.1 to 1.9.x.

## 0.3.0

First public release. Firebird 5.0.4, ICU 71.1, iOS 15.0 or later, device
slice only. Verified on a device with Xcode 27.2 and Flutter 3.47.8.

Fixes found while testing on a device:

- The asset list is read with `AssetManifest.loadFromAssetBundle`: Flutter
  3.47 no longer writes `AssetManifest.json`.
- Package assets are looked up under `packages/fb_ios_embedded/assets/fb/`.
- `describeSetup()` compiles (a cascade inside `?:` needed parentheses).
- Restarting the same bundle no longer fails with "File exists": stale ICU
  symlinks are listed with `followLinks: false` and removed.
- `FirebirdIbUtil.framework` and the `lib/libib_util.dylib` symlink: the
  engine loads `ib_util` on every start.
- The minimum iOS version is 15.0, as required by Flutter 3.47.

## 0.2.0

Unpublished. One framework per library; configuration generated on every
launch; data redeployed when the bundle path changes.
