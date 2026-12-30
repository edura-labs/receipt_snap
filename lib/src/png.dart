import 'dart:convert';
import 'dart:typed_data';

import 'zip_io.dart' if (dart.library.js_interop) 'zip_web.dart';

/// Writes a PNG from [strips] of whole rows, four bytes a pixel, so the picture is never in memory as a whole.
Future<Uint8List> encodePng(int width, int height, Stream<Uint8List> strips) async {
  final header = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8) // bits per channel
    ..setUint8(9, 6); // red, green, blue and alpha
  final out = BytesBuilder(copy: false)..add(const [137, 80, 78, 71, 13, 10, 26, 10]);
  _chunk(out, 'IHDR', Uint8List.sublistView(header));
  _chunk(out, 'IDAT', await zip(strips.map((strip) => _filtered(strip, width * 4))));
  _chunk(out, 'IEND', Uint8List(0));
  return out.takeBytes();
}

/// Each row starts with the number of its filter: 0, for none.
Uint8List _filtered(Uint8List strip, int row) {
  final rows = strip.length ~/ row;
  final out = Uint8List(rows * (row + 1));
  for (var i = 0; i < rows; i++) {
    out.setRange(i * (row + 1) + 1, (i + 1) * (row + 1), strip, i * row);
  }
  return out;
}

void _chunk(BytesBuilder out, String type, Uint8List data) {
  final name = ascii.encode(type);
  var crc = 0xFFFFFFFF;
  for (final bytes in [name, data]) {
    for (final byte in bytes) {
      crc = _crcs[(crc ^ byte) & 0xFF] ^ (crc >>> 8);
    }
  }
  Uint8List number(int value) => Uint8List.sublistView(ByteData(4)..setUint32(0, value));
  out
    ..add(number(data.length))
    ..add(name)
    ..add(data)
    ..add(number(crc ^ 0xFFFFFFFF));
}

final Uint32List _crcs = Uint32List.fromList([
  for (var i = 0; i < 256; i++)
    Iterable<int>.generate(8).fold(i, (crc, _) => crc.isOdd ? 0xEDB88320 ^ (crc >>> 1) : crc >>> 1),
]);
