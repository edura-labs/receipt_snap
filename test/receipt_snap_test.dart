// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:receipt_snap/receipt_snap.dart';

const red = Color(0xFFFF0000), green = Color(0xFF00FF00), blue = Color(0xFF0000FF), white = Color(0xFFFFFFFF);

/// An image that loads when told to.
class SlowImage extends ImageProvider<SlowImage> {
  final done = Completer<ImageInfo>();

  @override
  Future<SlowImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(SlowImage key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(done.future);

  Future<void> load(Color color) async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawPaint(Paint()..color = color);
    done.complete(ImageInfo(image: await recorder.endRecording().toImage(10, 10)));
  }
}

class Picture {
  Picture(this.bytes, this.width, this.height);
  final ByteData bytes;
  final int width, height;

  Color at(int x, int y) {
    final i = (y * width + x) * 4;
    return Color.fromARGB(bytes.getUint8(i + 3), bytes.getUint8(i), bytes.getUint8(i + 1), bytes.getUint8(i + 2));
  }
}

void main() {
  late BuildContext page;

  Future<void> open(WidgetTester tester, {ThemeData? theme, Widget Function(Widget)? wrap}) {
    final body = Builder(builder: (context) {
      page = context;
      return const Text('Page');
    });
    return tester.pumpWidget(MaterialApp(theme: theme, home: Scaffold(body: wrap?.call(body) ?? body)));
  }

  /// Runs [take] with real time, drawing frames until it is done.
  Future<Snap> run(WidgetTester tester, Future<Snap> Function() take) async {
    Snap? snap;
    Object? error;
    await tester.runAsync(() async {
      unawaited(take().then((it) => snap = it, onError: (Object it) => error = it));
      while (snap == null && error == null) {
        await tester.pump(const Duration(milliseconds: 20));
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
    });
    if (error case final error?) throw error;
    return snap!;
  }

  Future<Picture> decode(WidgetTester tester, Snap snap) async => (await tester.runAsync(() async {
        final image = (await (await ui.instantiateImageCodec(snap.png)).getNextFrame()).image;
        return Picture(
            (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!, image.width, image.height);
      }))!;

  testWidgets('takes a widget that is not on the screen, at the size asked for', (tester) async {
    await open(tester);
    final snap = await run(tester, () => snapWidget(page, const SizedBox(height: 50, child: ColoredBox(color: red))));
    expect((snap.width, snap.height, snap.complete), (1200, 150, true));
    final picture = await decode(tester, snap);
    expect((picture.width, picture.height), (1200, 150));
    expect(picture.at(600, 75), red);
  });

  testWidgets('shows nothing on the screen, takes no taps and leaves nothing behind', (tester) async {
    var taps = 0;
    await open(tester, wrap: (body) => GestureDetector(onTap: () => taps++, child: Center(child: body)));
    final images = SlowImage();
    late Future<Snap> taking;
    await tester.runAsync(() async {
      taking = snapWidget(page, Column(children: [const Text('Receipt'), Image(image: images, height: 10)]));
      await tester.pump();
    });
    final semantics = tester.ensureSemantics();
    await tester.pump();
    expect(find.text('Receipt'), findsOneWidget);
    expect(find.bySemanticsLabel('Receipt'), findsNothing);
    expect(find.text('Receipt').hitTestable(), findsNothing);
    await tester.tap(find.text('Page'));
    expect(taps, 1);
    await tester.runAsync(() => images.load(red));
    await run(tester, () => taking);
    await tester.pump();
    expect(find.text('Receipt'), findsNothing);
    semantics.dispose();
  });

  testWidgets('a picture taller than one go has every row in its place', (tester) async {
    await open(tester);
    // 6000 logical pixels at 3x is 18000 pixels: five strips.
    final snap = await run(
      tester,
      () => snapWidget(
        page,
        Column(children: [
          for (var i = 0; i < 600; i++) Container(height: 10, color: Color(0xFF000000 | i * 401)),
        ]),
        width: 20,
      ),
    );
    expect((snap.width, snap.height), (60, 18000));
    final picture = await decode(tester, snap);
    expect((picture.width, picture.height), (60, 18000));
    for (var i = 0; i < 600; i++) {
      for (final y in [i * 30, i * 30 + 29]) {
        expect(picture.at(30, y), Color(0xFF000000 | i * 401), reason: 'row $y');
      }
    }
  });

  testWidgets('strips line up with an odd pixel ratio, and keep see-through colours', (tester) async {
    await open(tester);
    const half = Color(0x80FF0000);
    final snap = await run(
      tester,
      () => snapWidget(page, const SizedBox(height: 3333.3, child: ColoredBox(color: half)),
          width: 11.1, pixelRatio: 2.7, background: const Color(0x00000000)),
    );
    final picture = await decode(tester, snap);
    expect((picture.width, picture.height), ((11.1 * 2.7).ceil(), (3333.3 * 2.7).ceil()));
    for (final y in [0, 4095, 4096, 8191, 8192, 8990]) {
      expect(picture.at(10, y), half, reason: 'row $y');
    }
  });

  testWidgets('waits for images, in a widget and in a decoration', (tester) async {
    await open(tester);
    final one = SlowImage(), two = SlowImage();
    Timer? first, second;
    final snap = await run(tester, () {
      first = Timer(const Duration(milliseconds: 60), () => one.load(green));
      second = Timer(const Duration(milliseconds: 120), () => two.load(blue));
      return snapWidget(
        page,
        Column(children: [
          Image(image: one, width: 400, height: 10, fit: BoxFit.fill),
          Container(height: 10, decoration: BoxDecoration(image: DecorationImage(image: two, fit: BoxFit.fill))),
        ]),
        pixelRatio: 1,
      );
    });
    expect((first!.isActive, second!.isActive, snap.complete), (false, false, true));
    final picture = await decode(tester, snap);
    expect((picture.at(200, 5), picture.at(200, 15)), (green, blue));
  });

  testWidgets('waits for an image to fade in', (tester) async {
    await open(tester);
    final image = SlowImage();
    final snap = await run(tester, () {
      Timer(const Duration(milliseconds: 20), () => image.load(green));
      return snapWidget(
        page,
        Image(
          image: image,
          height: 10,
          width: 400,
          fit: BoxFit.fill,
          frameBuilder: (_, child, frame, __) => AnimatedOpacity(
              opacity: frame == null ? 0 : 1, duration: const Duration(milliseconds: 300), child: child),
        ),
        pixelRatio: 1,
      );
    });
    expect((await decode(tester, snap)).at(200, 5), green);
  });

  testWidgets('an image that fails or is too slow is left out, and it says so', (tester) async {
    await open(tester);
    final broken = SlowImage()..done.future.ignore();
    final failed = await run(tester, () {
      Timer(const Duration(milliseconds: 20), () => broken.done.completeError('offline'));
      return snapWidget(page, Image(image: broken, height: 10, errorBuilder: (_, __, ___) => const Text('No logo')));
    });
    expect(failed.complete, isFalse);

    final late = await run(
      tester,
      () => snapWidget(page, Image(image: SlowImage(), height: 10), timeout: const Duration(milliseconds: 50)),
    );
    expect(late.complete, isFalse);
  });

  testWidgets('uses the theme, direction and text style of the page', (tester) async {
    late TextDirection direction;
    late TextStyle style;
    late Color primary;
    late MediaQueryData media;
    await open(
      tester,
      wrap: (body) => MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2), padding: EdgeInsets.all(40)),
        child: Theme(
          data: ThemeData(colorScheme: const ColorScheme.light(primary: green, surface: blue)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: DefaultTextStyle(style: const TextStyle(fontSize: 21), child: body),
          ),
        ),
      ),
    );
    final snap = await run(
      tester,
      () => snapWidget(
        page,
        Builder(builder: (context) {
          direction = Directionality.of(context);
          style = DefaultTextStyle.of(context).style;
          primary = Theme.of(context).colorScheme.primary;
          media = MediaQuery.of(context);
          return const ListTile(title: Text('Needs a Material'));
        }),
        padding: const EdgeInsets.all(8),
      ),
    );
    expect((direction, style.fontSize, primary), (TextDirection.rtl, 21, green));
    expect((media.textScaler, media.padding, media.devicePixelRatio), (TextScaler.noScaling, EdgeInsets.zero, 3));
    expect((await decode(tester, snap)).at(3, 3), blue);
  });

  testWidgets('works from a CupertinoApp, without its error text style', (tester) async {
    late TextStyle style;
    await tester.pumpWidget(CupertinoApp(
      theme: const CupertinoThemeData(scaffoldBackgroundColor: green),
      home: Builder(builder: (context) {
        page = context;
        return const SizedBox();
      }),
    ));
    final snap = await run(
      tester,
      () => snapWidget(page, Builder(builder: (context) {
        style = DefaultTextStyle.of(context).style;
        return const SizedBox(height: 10);
      })),
    );
    expect(style.decorationStyle, isNot(TextDecorationStyle.double));
    expect((await decode(tester, snap)).at(5, 5), green);
  });

  testWidgets('says what to do when the widget has no height of its own', (tester) async {
    await open(tester);
    final onError = FlutterError.onError;
    FlutterError.onError = (_) {};
    Object? error;
    try {
      await run(tester, () => snapWidget(page, ListView(children: const [Text('Row')])));
    } catch (e) {
      error = e;
    }
    FlutterError.onError = onError;
    expect('$error', contains('pass one to snapWidget'));

    final snap = await run(tester, () => snapWidget(page, ListView(children: const [Text('Row')]), height: 100));
    expect(snap.height, 300);
  });

  testWidgets('a delay gives the widget time', (tester) async {
    await open(tester);
    final snap = await run(
      tester,
      () => snapWidget(
        page,
        FutureBuilder(
          future: Future<Color>.delayed(const Duration(milliseconds: 50), () => green),
          builder: (_, color) => Container(height: 10, color: color.data ?? red),
        ),
        delay: const Duration(milliseconds: 150),
      ),
    );
    expect((await decode(tester, snap)).at(5, 5), green);
  });
}
