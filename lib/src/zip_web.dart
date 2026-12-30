import 'dart:js_interop';
import 'dart:typed_data';

/// Compresses [data] in the zlib format, with the browser's own compressor.
Future<Uint8List> zip(Stream<Uint8List> data) async {
  final stream = _CompressionStream('deflate');
  final out = _Response(stream.readable).arrayBuffer().toDart;
  final writer = stream.writable.getWriter();
  await for (final bytes in data) {
    await writer.write(bytes.toJS).toDart;
  }
  await writer.close().toDart;
  return (await out).toDart.asUint8List();
}

@JS('CompressionStream')
extension type _CompressionStream._(JSObject _) implements JSObject {
  external _CompressionStream(String format);
  external JSObject get readable;
  external _Writable get writable;
}

extension type _Writable._(JSObject _) implements JSObject {
  external _Writer getWriter();
}

extension type _Writer._(JSObject _) implements JSObject {
  external JSPromise<JSAny?> write(JSUint8Array bytes);
  external JSPromise<JSAny?> close();
}

@JS('Response')
extension type _Response._(JSObject _) implements JSObject {
  external _Response(JSObject body);
  external JSPromise<JSArrayBuffer> arrayBuffer();
}
