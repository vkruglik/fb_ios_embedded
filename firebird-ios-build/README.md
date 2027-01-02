# firebird-ios-build — cross-building embedded Firebird 5 for iOS

One script that builds the Firebird 5 embedded engine and ICU for iOS
devices (`arm64`, iOS 15.0 or later) from a clean `FirebirdSQL/firebird`
checkout and packages each library as its own `.xcframework`. The output
goes into the [`fb_ios_embedded`](../README.md) Flutter plugin, or into any
iOS app that loads `libfbclient` itself.

**Verified build:** Firebird `v5.0.5`, ICU 71.1, Mac mini M4, iOS SDK 27.3.
The engine was tested on an iPhone 17 Pro Max (iOS 27.3.1). Before that,
`v5.0.4` with Xcode 27.2 (iOS SDK 27.2) passed a full device test on the same
phone (iOS 27.2.1), including `UNICODE_CI` on Cyrillic text. The first run
also clones the vcpkg submodule and downloads the ICU and LLVM sources.

The approach follows Firebird's own CI: the Android job's
`--with-cross-build=<platform>` (one `make` runs the native phase for host
tools and the cross phase for the target) combined with the macOS job's
`--with-builtin-tommath --with-builtin-tomcrypt`.

## Contents

```
firebird-ios-build/
├── build_firebird_ios.sh        the build: patches → vcpkg ICU and libc++ → configure → make → checks → xcframeworks
├── fetch_firebird_msg.sh        firebird.msg from the official macOS package of the same tag
├── install_into_plugin.sh       copies the output into fb_ios_embedded (ios/Frameworks, assets/fb)
├── builds/posix/
│   ├── make.ios.arm64           platform file for the device (CROSS_CONFIG=ios.arm64)
│   └── make.ios.arm64.sim       Apple Silicon simulator (only with FB_IOS_SIM=1)
├── ios-tools/ios-clang(++)      compiler wrappers for the cross phase
├── vcpkg-custom-triplets/       fb-arm64-ios, fb-arm64-ios-simulator
├── vcpkg-overlay-ports/icu/     the vcpkg port of ICU 71.1, adjusted for iOS
├── vcpkg-overlay-ports/libcxx/  Firebird's port of LLVM libc++ 13.0.1, adjusted for iOS
└── patches/                     four patches to the Firebird sources
```

## Requirements

- An Apple Silicon Mac with Xcode; `xcode-select -p` must point inside
  `Xcode.app`.
- Homebrew tools, as in Firebird's macOS CI job:
  `brew install automake autoconf-archive libtool ninja pkg-config cmake`.
- A Python 3 that has `distutils`. Firebird's `configure` builds the host
  libc++ (LLVM 13) through vcpkg, and its `utils/merge_archives.py` imports
  `distutils`, which Python 3.12 removed. The macOS system Python (3.9)
  has it. If CMake picks a newer Python (for example Homebrew's), install
  setuptools into it: `python3 -m pip install --break-system-packages setuptools`.
  Otherwise the build stops with `No module named 'distutils'` in
  `vcpkg/buildtrees/libcxx/build-fb-arm64-osx-rel-out.log`, followed by
  `'type_traits' file not found` while compiling `gpre`.

## Running

```bash
mkdir -p ~/fb && cd ~/fb
git clone https://github.com/FirebirdSQL/firebird.git firebird-ios
cd firebird-ios && git checkout v5.0.5

/path/to/firebird-ios-build/fetch_firebird_msg.sh 5.0.5 ~/fb/firebird.msg
FB_MSG_FILE=~/fb/firebird.msg /path/to/firebird-ios-build/build_firebird_ios.sh 2>&1 | tee ~/fb/build.log

/path/to/firebird-ios-build/install_into_plugin.sh ~/fb/firebird-ios/ios-out /path/to/fb_ios_embedded
```

Environment variables:

| Variable | Meaning |
|---|---|
| `FB_MSG_FILE` | path to `firebird.msg` (see below) |
| `FB_IOS_MIN` | minimum iOS version, `15.0` by default; must match the plugin's podspec |
| `FB_IOS_SIM=1` | also build the simulator slice |
| `FB_IOS_OUT` | output directory, `<checkout>/ios-out` by default |
| `FB_SKIP_VCPKG=1` | on repeated runs, do not ask vcpkg about ICU and libc++ that are already installed; what is missing is still built |
| `FB_SKIP_BUILD=1` | skip configure and make; only collect, check and package an already built tree |

A repeated run is the same command: the script runs `distclean`, removes
everything in `extern/` that is not in git (`distclean` leaves the objects of
re2, libcds and int128 there, and make would link them as they are) and
recognises patches that are already applied.

**`firebird.msg`.** The cross phase builds `build_file` for iOS, so the
message file cannot be produced on the Mac. The file does not depend on the
platform: the one from the official macOS package of the same tag is
byte-identical to a native build. `fetch_firebird_msg.sh` downloads that
package from the Firebird release on GitHub, checks its SHA-256 digest and
extracts the file without installing anything.

## Output

`ios-out/xcframeworks/` — 12 frameworks: `Firebird` (libfbclient),
`FirebirdEngine`, `FirebirdIntl`, `FirebirdIbUtil`, `FirebirdSrp`,
`FirebirdChaCha`, `FirebirdLegacyAuth`, `FirebirdLegacyUserManager`,
`FirebirdUdrEngine`, `ICUdata`, `ICUuc`, `ICUi18n`.

`ios-out/assets/` — `firebird.msg`, `firebird.conf`, `plugins.conf`,
`fbintl.conf`, `databases.conf` (templates), `icu_version.txt` and
`plugin_frameworks.txt` (read by the plugin).

The script checks every library before packaging: `arm64` (`lipo`),
`platform IOS` (`vtool`), and no dependencies outside `@rpath/`, `/usr/lib`
and `/System` (`otool -L`). It also checks that no Firebird library uses the
system libc++ or the private `__ulock_*` functions. libc++, tommath and
tomcrypt are linked statically. The device slice is about 50 MB.

## Problems solved, and where

Each row is a real stop of the build or of the device test, with the fix.

| Stop | Fix |
|---|---|
| `mac_utils.m` uses `SecTaskCreateFromSelf` / `SecTaskCopyValueForEntitlement`, absent from the iOS SDK | `patches/0001`: on iOS `isSandboxed()` returns `true` |
| `system()` is unavailable on iOS (`utl.cpp` EDIT in isql, replication archive commands, isql SHELL) | `patches/0002`: under `#ifdef IOS` the call fails instead (`IOS` is already known to Firebird) |
| the libc++ of Xcode 27 reads `propagate_on_container_*` from `std::allocator_traits`, which Firebird's `PoolAllocator` specialisation did not declare | `patches/0003`: the members with standard defaults |
| on Darwin Firebird opens ICU with `dlopen("lib/libicuuc.<ver>.dylib")` relative to the working directory; an app signed for distribution (TestFlight, App Store: no `get-task-allow`) may not load a relative path, and attach fails with "Could not find acceptable ICU library" (a development build works) | `patches/0004`: on iOS the path is made absolute under the Firebird root, `$FIREBIRD/lib/…` |
| on Darwin, `configure.ac` adds the libc++ of the *macOS* vcpkg triplet to all phases | `make.ios.arm64` filters these flags out of `AC_CFLAGS/AC_CXXFLAGS/AC_LDFLAGS` and puts the same library built for iOS in their place |
| with the system libc++ the process crashes (`SIGSEGV` in `re2::RE2::~RE2()` → `operator delete` → `MemPool::releaseBlock`) when a statement with `SIMILAR TO` is released, for example on detach. Firebird replaces the global `operator new/delete`; the `std::string` functions inside `libc++.1.dylib` still allocate with the system allocator, and Firebird's `delete` takes that memory for a pool block | static libc++ 13.0.1, as in Firebird's macOS build: `vcpkg-overlay-ports/libcxx`, headers through `ios-tools/ios-clang++`, the library through `AC_LDFLAGS` in `make.ios.arm64` |
| libc++ 13 calls the private `__ulock_wait` / `__ulock_wake` on iOS 13 and later; App Store Connect rejects private API | the overlay port switches `atomic.cpp` to its portable variant |
| the cross phase takes its config header from `src/include/cross/<CROSS_CONFIG>`, which exists for Android only | the script generates `src/include/cross/ios.arm64` from the native `autoconfig.auto` |
| vcpkg 2023-08 refuses package arguments in manifest mode, and `VCPKG_FEATURE_FLAGS=-manifests` no longer helps | vcpkg runs from outside the Firebird tree (classic mode) |
| classic mode would take ICU 73.1 from the vcpkg tree, while Firebird pins 71.1; different ICU versions give different `COLL-VERSION` in databases | the ICU 71.1 port ships here as an overlay (`vcpkg-overlay-ports/icu`, vcpkg git tree `13fe0c90`) |
| the manifest-mode install that `configure` runs for the host may remove other packages from `vcpkg_installed` | iOS ICU goes into its own `vcpkg_installed_ios/` |
| ICU's `pkgdata` calls `system()` | the overlay port builds ICU for iOS with `--disable-tools --disable-extras`; host tools build the data via `--with-cross-build` |
| `extern/decNumber` compiles with bare `$(CC)`: `string.h` not found | `make.ios.arm64` exports `CROSS_FLAGS`, as the Android file does |
| libcds (CMake) wants a single file in `CMAKE_CXX_COMPILER`; the host `MACOSX_DEPLOYMENT_TARGET` added `-mmacosx-version-min` next to the iOS flag | `CC`/`CXX` are the `ios-tools` wrappers that append `-arch arm64 -isysroot <iOS SDK> <min iOS>` at the end; `MACOSX_DEPLOYMENT_TARGET` is unexported, `SDKROOT` is the iOS SDK |
| with builtin tommath/tomcrypt the native phase builds them inside `extern/`, and the cross phase then links those macOS objects | `make.ios.arm64` deletes `*.o/*.lo/*.la` and `.libs` in `extern/libtommath` and `extern/libtomcrypt` before the cross phase |
| CMake 4 leaves `CMAKE_OSX_SYSROOT` empty and vcpkg 2023-08 writes an empty `-isysroot`, which swallows the next flag: "C compiler cannot create executables" for host ICU | the script exports `SDKROOT` (the macOS SDK), as Firebird's macOS CI job does; the cross phase overrides it |
| the cross phase puts libraries flat into `gen/Release/firebird/` | the collection step looks in both layouts |
| App Store Connect rejects loose `.dylib` files and nested frameworks | one library = one framework = one `.xcframework`; `install_name_tool` rewrites ids and references to `@rpath/<FW>.framework/<FW>` |
| the engine loads `ib_util` on every start (`EngineStartup::init`) and logs "ib_util init failed" without it | `libib_util.dylib` becomes `FirebirdIbUtil.framework`; the plugin adds the `lib/libib_util.dylib` symlink |

## Another 5.0.x tag

The patches apply to both v5.0.4 and v5.0.5.

The platform files and triplets do not depend on the tag. If a patch does
not apply (`git apply --check` fails), the script stops and names it; apply
the same few lines by hand and save the result as the new patch. The
`cross1/cross2` scheme and `src/include/cross/` are the same across 5.x.

Typical stops on a new tag or Xcode:

1. `autogen.sh` cannot find `glibtoolize`: `brew install libtool`.
2. vcpkg ICU or libc++ fails for the triplet: see
   `vcpkg/buildtrees/icu/*.log` or `vcpkg/buildtrees/libcxx/*.log`.
3. "no such function / header" in the cross phase: fix
   `src/include/cross/ios.arm64` through the `sed` at step 2a of the script,
   not the sources. A `duplicate symbol` from an anonymous namespace: a patch
   in `patches/`.
4. `building for iOS, but linking … built for macOS` with
   `vcpkg_installed/fb-arm64-osx` in the path: the `filter-out` in
   `make.ios.arm64` no longer matches; see the real `AC_CXXFLAGS` /
   `AC_LDFLAGS` in `gen/make.defaults`.
5. `platform MACOS` at step 5: the host compiler got into the cross phase;
   check `CC`/`CXX` in `gen/make.crossPlatform`.

## ICU path

Firebird on Darwin opens ICU with `dlopen("lib/libicuuc.<ver>.dylib")`
relative to the working directory (`src/common/unicode_util.cpp`). With the
plugin's symlinks and `chdir` that works in a development build, but an app
signed for distribution (TestFlight, App Store) may not `dlopen()` a relative
path: attach fails with "Could not find acceptable ICU library" (found on
iOS 27.2.1, TestFlight, 03.12.2026). `patches/0004` makes the path absolute
under the Firebird root (`$FIREBIRD/lib/libicuuc.<ver>.dylib`), where the
plugin keeps the symlinks to the ICU frameworks; the `chdir` stays harmless.
`ib_util` was never affected: the engine already loads it by an absolute
path.

## License

The scripts, platform files, wrappers and triplets are MIT-licensed. The
patches modify Firebird source files and are under the license of the file
they modify (IPL 1.0 or IDPL 1.0). The ICU overlay port is derived from
vcpkg (MIT, `vcpkg-overlay-ports/LICENSE.vcpkg.txt`), the libcxx port from
the one in the Firebird sources.
