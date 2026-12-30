# receipt_snap

Turns a receipt, or any other widget, into a sharp PNG to save or share. One function, no dependencies.

[![CI](https://github.com/edura-labs/receipt_snap/actions/workflows/ci.yml/badge.svg)](https://github.com/edura-labs/receipt_snap/actions/workflows/ci.yml)
[![Licence: MIT](https://img.shields.io/badge/licence-MIT-blue.svg)](https://github.com/edura-labs/receipt_snap/blob/main/LICENSE)

| A receipt that is not on the screen | A statement taller than the screen |
| --- | --- |
| <img alt="A receipt that was never on the screen becomes an image to share" width="240" src="https://raw.githubusercontent.com/edura-labs/receipt_snap/main/doc/receipt_light.webp"> | <img alt="A statement much taller than the screen becomes one image" width="240" src="https://raw.githubusercontent.com/edura-labs/receipt_snap/main/doc/tall_light.webp"> |
| <img alt="A receipt that was never on the screen becomes an image to share, in dark mode" width="240" src="https://raw.githubusercontent.com/edura-labs/receipt_snap/main/doc/receipt_dark.webp"> | <img alt="A statement much taller than the screen becomes one image, in dark mode" width="240" src="https://raw.githubusercontent.com/edura-labs/receipt_snap/main/doc/tall_dark.webp"> |

```dart
final snap = await snapWidget(context, const Receipt());
// snap.png holds the bytes of a PNG file.
```

## What it does

- **Takes widgets that are not on the screen.** Design the receipt apart from the page it is shared from.
- **Any height.** A tall widget is taken in strips and joined into one PNG, so it is not cropped or blurred by the
  limits of the graphics chip.
- **Waits for images**, also those in a decoration and those that fade in, and tells you when one did not load. There
  is no delay to guess.
- **Looks like your app.** Themes, text direction, localizations and the providers above your pages all work.
- **The same from every device.** Width, sharpness and text size do not depend on the phone.
- **Works on the web** as it does everywhere else.

## Use

| Option | Default | What it does |
| --- | --- | --- |
| `width` | 400 | The width the widget gets, in logical pixels |
| `height` | as tall as it wants | A fixed height, for a widget with a `ListView`, `Expanded` or `Spacer` |
| `pixelRatio` | 3 | How many pixels each logical pixel becomes |
| `padding` | none | Space around the widget |
| `background` | the theme's | The colour behind the widget. Use a transparent colour for none |
| `textScaler` | no scaling | Pass `MediaQuery.textScalerOf(context)` to follow the text size chosen on the device |
| `delay` | zero | Extra time for anything else in the widget, such as an animation or a request |
| `timeout` | 10 s | How long to wait for images. The picture is then taken without them |

You get a `Snap` with the `png`, its `width` and `height` in pixels, and `complete`, which is false when an image is
missing:

```dart
final snap = await snapWidget(context, const Receipt());
if (!snap.complete) return showError('The logo did not load. Try again.');
```

To share it, with [share_plus](https://pub.dev/packages/share_plus):

```dart
await SharePlus.instance.share(ShareParams(
  files: [XFile.fromData(snap.png, mimeType: 'image/png')],
  fileNameOverrides: ['receipt.png'],
));
```

A receipt that is always light, also in dark mode:

```dart
await snapWidget(context, Theme(data: ThemeData.light(), child: const Receipt()), background: Colors.white);
```

## Good to know

- **A scrolling list has no height of its own.** Use a `Column` with all the rows, or `shrinkWrap: true`.
- **Showing a tall picture in the app:** use `Image.memory(snap.png, cacheWidth: 800)`. Flutter squashes images that are
  taller than the graphics chip can show, often 8192 pixels. The PNG itself is fine.
- **A new copy of the widget is taken**, not the one on the screen, so pass it what it should show. Providers inside a
  page are not above the picture: read them first and pass the values.
- **Maps, web views, video and camera previews stay empty**, as these are not drawn by Flutter.
- **Fonts loaded while the app runs**, as with google_fonts, must be loaded first.
- **On the web**, images from another site need that site's permission (CORS).
- **Keep `width` times `pixelRatio` under 4096.** Only the height has no limit.
- In a widget test, call it inside `tester.runAsync` and pump frames until it is done.

Works on Android, iOS, web, macOS, Windows and Linux, with Flutter 3.27 and later.
