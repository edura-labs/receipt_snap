import 'dart:io';
import 'dart:typed_data';

/// Compresses [data] in the zlib format.
Future<Uint8List> zip(Stream<Uint8List> data) async {
  final out = BytesBuilder(copy: false);
  await data.cast<List<int>>().transform(zlib.encoder).forEach(out.add);
  return out.takeBytes();
}
