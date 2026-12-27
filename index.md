---
title: "Firebird SQL 5 Embedded for iOS"
description: >-
  Run the Firebird 5 database engine inside your iPhone app: Firebird 5.0.4
  and ICU as signed xcframeworks, built from source, with a Flutter plugin
  for the fbdb driver.
---

# Firebird SQL 5 Embedded for iOS

**fb_ios_embedded** puts the Firebird 5 embedded database engine into an
iPhone app. The engine runs inside the app process, with no server and no
network: a database is a file in the app container.

- **Firebird 5.0.4** and **ICU 71.1** as 12 signed `.xcframework`s for
  `arm64` devices, iOS 15.0 or later.
- `UNICODE` / `UNICODE_CI` collations work.
- Builds signed for distribution work: verified through TestFlight, and
  used by an app that has passed App Store review.
- Built from the unmodified Firebird `v5.0.4` sources plus four small
  patches, by one script; GitHub Actions builds every release from source.
- A Flutter plugin for the [fbdb](https://pub.dev/packages/fbdb) driver,
  the iOS counterpart of
  [fb_5_embedded](https://github.com/hipercompl/fb_5_embedded) for Android.
- The frameworks are not Flutter-specific: any iOS app that loads
  `libfbclient` itself can embed them.

## Get it

- Source, build kit, CI and releases:
  [github.com/vkruglik/fb_ios_embedded](https://github.com/vkruglik/fb_ios_embedded)
- Flutter plugin:
  [pub.dev/packages/fb_ios_embedded](https://pub.dev/packages/fb_ios_embedded)
- Building the binaries yourself:
  [firebird-ios-build/README.md](https://github.com/vkruglik/fb_ios_embedded/blob/main/firebird-ios-build/README.md)

## Flutter usage

```yaml
dependencies:
  fb_ios_embedded: ^0.3.1
  fbdb: ^1.8.1
```

```dart
await fb_embedded.setUpEmbedded();
final db = await FbDb.attach(
  database: path,
  user: 'SYSDBA',
  options: FbOptions(libFbClient: fb_embedded.getFbClientPath()),
);
```

Full instructions, how it works and troubleshooting are in the
[README](https://github.com/vkruglik/fb_ios_embedded#readme).

## Firebird upstream

iOS support is tracked in Firebird issue
[#7973](https://github.com/FirebirdSQL/firebird/issues/7973); the source
changes are proposed in pull request
[#9365](https://github.com/FirebirdSQL/firebird/pull/9365).

## License

The scripts and the plugin code are MIT-licensed. The Firebird and ICU
binaries remain under their own licenses (IPL 1.0, IDPL 1.0, Unicode
License); see
[THIRD_PARTY_NOTICES.md](https://github.com/vkruglik/fb_ios_embedded/blob/main/THIRD_PARTY_NOTICES.md).
Firebird is a registered trademark of the Firebird Foundation; this
project is not affiliated with or endorsed by the Firebird Project.
