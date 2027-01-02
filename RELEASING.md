# Releasing

The binaries are never committed to git. A release goes like this:

1. Update `version` in `pubspec.yaml` and `s.version` in
   `ios/fb_ios_embedded.podspec`, add a `CHANGELOG.md` entry. Check the
   formatting with a current stable Dart SDK (pub.dev takes 10 points off
   for a file that does not match the formatter). `flutter pub get` comes
   first: without it the formatter does not know the package's language
   version and reports files that are in fact correct.

   ```bash
   flutter pub get
   dart format --output=none --set-exit-if-changed .   # must report 0 changed
   ```

   Then commit and push `main`. If the build kit, the Firebird tag or the
   workflow has changed, run **Build Firebird for iOS** by hand on `main`
   first (Actions → Run workflow): it builds everything and makes no release.
   When it is green, tag `v<version>` and push the tag.
2. The **Build Firebird for iOS** workflow builds the binaries from source
   and attaches `fb_ios_embedded-binaries-v<version>.zip` (with its
   `.sha256`) to the GitHub release.
3. On a Mac, in a clean clone of this repository at the tag:

   ```bash
   curl -fLO https://github.com/vkruglik/fb_ios_embedded/releases/download/v<version>/fb_ios_embedded-binaries-v<version>.zip
   curl -fLO https://github.com/vkruglik/fb_ios_embedded/releases/download/v<version>/fb_ios_embedded-binaries-v<version>.zip.sha256
   shasum -a 256 -c fb_ios_embedded-binaries-v<version>.zip.sha256
   firebird-ios-build/install_into_plugin.sh fb_ios_embedded-binaries-v<version>.zip .
   ```

4. Run the example on a device: `cd example && flutter run -d <device> --release`
   (a release run needs no VM service connection), then Paths → Deploy →
   Create database → Write/read → Collation → SIMILAR TO → Version → Detach.
   The app must still be running after Detach: up to 0.3.1 it crashed there
   after a `SIMILAR TO` query.
5. Clean up before publishing — both would otherwise go into the package or
   trigger a warning:

   ```bash
   rm fb_ios_embedded-binaries-v<version>.zip fb_ios_embedded-binaries-v<version>.zip.sha256
   git checkout -- example/ios/Runner.xcodeproj/project.pbxproj   # Flutter adds its Swift packages on run
   git status --short                                             # must print nothing
   ```

6. `dart pub publish --dry-run` (expect 0 warnings and about 19 MB), then
   `dart pub publish`. `.pubignore` lets the binaries into the package while
   `.gitignore` keeps them out of git.
