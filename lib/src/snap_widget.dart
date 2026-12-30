// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart' show CupertinoTheme;
import 'package:flutter/material.dart' show Material, Theme;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'png.dart';

/// A widget as an image.
class Snap {
  /// Creates a snap.
  const Snap({required this.png, required this.width, required this.height, required this.complete});

  /// The image as the bytes of a PNG file, ready to save or share.
  ///
  /// To show a tall one in the app, use `Image.memory` with a `cacheWidth` that keeps it under 4096 pixels high. Flutter
  /// squashes images that are taller than the graphics chip can show.
  final Uint8List png;

  /// The width of the image in pixels.
  final int width;

  /// The height of the image in pixels.
  final int height;

  /// Whether every image in the widget is in the picture. False when one failed to load, or was too slow.
  final bool complete;
}

/// The tallest image taken in one go. Graphics chips crop, blur or refuse images above a size of their own, and 4096
/// pixels works on all of them.
const _oneGo = 4096;

/// Lays out [widget] away from the screen, waits for its images, and returns it as a PNG.
///
/// The widget does not need to be on the screen, and can be much taller than it. It has the themes, text direction and
/// text style found at [context], and everything above the nearest [Overlay], such as localizations and providers.
///
/// The picture is [width] logical pixels wide and as tall as the widget wants to be, or [height] when that is given.
/// Every logical pixel becomes [pixelRatio] pixels, so the same receipt looks the same from every device.
///
/// Behind the widget is [background], or the background colour of the theme. Use a transparent colour for none.
///
/// Text has the size given in the widget. Pass a [textScaler] to follow the text size chosen on the device.
///
/// Images that are still loading are waited for, and so are images that fade in, for at most [timeout]. The picture is
/// then taken without them, and [Snap.complete] is false. With a [delay], anything else in the widget gets that much
/// extra time, such as an animation or a request.
///
/// Throws a [FlutterError] when the widget cannot be laid out, such as a `ListView` without a height.
Future<Snap> snapWidget(
  BuildContext context,
  Widget widget, {
  double width = 400,
  double? height,
  double pixelRatio = 3,
  EdgeInsetsGeometry padding = EdgeInsets.zero,
  Color? background,
  TextScaler textScaler = TextScaler.noScaling,
  Duration delay = Duration.zero,
  Duration timeout = const Duration(seconds: 10),
}) async {
  assert(width > 0 && width.isFinite && (height == null || height > 0 && height.isFinite) && pixelRatio > 0);
  final overlay = Overlay.of(context);
  final themes = InheritedTheme.capture(from: context, to: overlay.context);
  final direction = Directionality.of(context);
  final material = context.findAncestorWidgetOfExactType<Theme>() != null;
  final color = background ??
      (material ? Theme.of(context).colorScheme.surface : CupertinoTheme.of(context).scaffoldBackgroundColor);
  var style = DefaultTextStyle.of(context).style;
  // The red text with yellow lines that an app shows outside a page.
  if (style.decorationStyle == TextDecorationStyle.double) {
    style =
        (material ? Theme.of(context).textTheme.bodyMedium : null) ?? CupertinoTheme.of(context).textTheme.textStyle;
  }

  final key = GlobalKey();
  final entry = OverlayEntry(
    maintainState: true,
    builder: (context) => _Desk(
      width: width,
      height: height,
      child: themes.wrap(
        Directionality(
          textDirection: direction,
          child: MediaQuery(
            data: (MediaQuery.maybeOf(context) ?? const MediaQueryData()).copyWith(
              devicePixelRatio: pixelRatio,
              textScaler: textScaler,
              padding: EdgeInsets.zero,
              viewPadding: EdgeInsets.zero,
              viewInsets: EdgeInsets.zero,
            ),
            child: ExcludeFocus(
              child: _Paper(
                key: key,
                child: _backed(
                  material: material,
                  color: color,
                  style: style,
                  child: Padding(padding: padding, child: widget),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  overlay.insert(entry);
  try {
    final time = Stopwatch()..start();
    await WidgetsBinding.instance.endOfFrame;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final complete = await _settle(key, () => timeout + delay - time.elapsed);
    final paper = key.currentContext?.findRenderObject();
    if (paper is! _RenderPaper || !paper.hasSize || paper.size.isEmpty || !paper.size.isFinite) {
      throw FlutterError.fromParts([
        ErrorSummary('The widget could not be laid out for its picture.'),
        ErrorDescription('It is given a width of $width and ${height ?? 'no limit on its height'}.'),
        ErrorHint(
          'A ListView, Expanded or Spacer needs a height: pass one to snapWidget, or use a Column, or shrinkWrap.',
        ),
      ]);
    }
    return await paper.snap(pixelRatio, complete);
  } finally {
    entry
      ..remove()
      ..dispose();
  }
}

Widget _backed({required bool material, required Color color, required TextStyle style, required Widget child}) =>
    material
        ? Material(color: color, textStyle: style, child: child)
        : ColoredBox(color: color, child: DefaultTextStyle(style: style, child: child));

/// Waits until every image below [key] has loaded and faded in. False when one failed or time ran out.
Future<bool> _settle(GlobalKey key, Duration Function() left) async {
  final seen = <ImageProvider>{};
  var complete = true;
  while (true) {
    await WidgetsBinding.instance.endOfFrame;
    final waits = <Future<void>>[];
    var fading = false;
    void visit(Element element) {
      final widget = element.widget;
      final provider = switch (widget) {
        Image(:final image) => image,
        DecoratedBox(decoration: BoxDecoration(:final image?)) => image.image,
        DecoratedBox(decoration: ShapeDecoration(:final image?)) => image.image,
        _ => null,
      };
      if (provider != null && seen.add(provider)) {
        waits.add(precacheImage(provider, element, onError: (_, __) => complete = false));
      }
      fading |= switch (widget) {
        FadeTransition(:final opacity) => opacity.status.isAnimating,
        RawImage(:final opacity?) => opacity.status.isAnimating,
        _ => false,
      };
      element.visitChildren(visit);
    }

    (key.currentContext as Element?)?.visitChildren(visit);
    if (waits.isEmpty && !fading) return complete;
    if (left() <= Duration.zero) return false;
    if (waits.isNotEmpty) {
      var late = false;
      await Future.wait(waits).timeout(left(), onTimeout: () {
        late = true;
        return const [];
      });
      if (late) return false;
    }
  }
}

/// Lays its child out at a size of its own, and shows nothing of it on the screen.
class _Desk extends SingleChildRenderObjectWidget {
  const _Desk({required this.width, required this.height, super.child});

  final double width;
  final double? height;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderDesk(BoxConstraints.tightFor(width: width, height: height));
}

class _RenderDesk extends RenderBox with RenderObjectWithChildMixin<RenderBox> {
  _RenderDesk(this.paper);

  final BoxConstraints paper;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() => child?.layout(paper);

  @override
  void paint(PaintingContext context, Offset offset) {}

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {}
}

/// Draws the widget into a layer that is never put on the screen, only into the picture.
class _Paper extends SingleChildRenderObjectWidget {
  const _Paper({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPaper();
}

class _RenderPaper extends RenderRepaintBoundary {
  Future<Snap> snap(double pixelRatio, bool complete) async {
    PaintingContext.repaintCompositedChild(this, debugAlsoPaintedParent: true);
    final layer = this.layer! as OffsetLayer;
    final width = (size.width * pixelRatio).ceil(), height = (size.height * pixelRatio).ceil();
    if (height <= _oneGo) {
      final image = await layer.toImage(Offset.zero & size, pixelRatio: pixelRatio);
      try {
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        return Snap(png: Uint8List.sublistView(bytes!), width: image.width, height: image.height, complete: complete);
      } finally {
        image.dispose();
      }
    }

    // Taken strip by strip, which also keeps the memory it needs small.
    Stream<Uint8List> strips() async* {
      for (var top = 0; top < height; top += _oneGo) {
        final rows = height - top < _oneGo ? height - top : _oneGo;
        final image = await layer.toImage(
          Rect.fromLTWH(0, top / pixelRatio, size.width, rows / pixelRatio),
          pixelRatio: pixelRatio,
        );
        try {
          final bytes = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
          // Rounding can add a row, which belongs to the next strip.
          yield Uint8List.sublistView(bytes!, 0, rows * width * 4);
        } finally {
          image.dispose();
        }
      }
    }

    return Snap(png: await encodePng(width, height, strips()), width: width, height: height, complete: complete);
  }
}
