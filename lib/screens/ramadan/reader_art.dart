// SPDX-License-Identifier: GPL-3.0-only
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

/// One serial queue per reader session. No URLs from the catalog or image cache.
class ReaderArt {
  ReaderArt(this._client, this._base);
  final http.Client _client;
  final Uri _base;
  Future<void> _tail = Future.value();

  Future<void> enqueue(Future<void> Function() task) =>
      _tail = _tail.then((_) => task());

  Future<ui.Image> decode(String id, bool cover, int width) async {
    if (_base.scheme != 'http' ||
        _base.host != '127.0.0.1' ||
        _base.userInfo.isNotEmpty ||
        !RegExp(r'^r27-s[1-9][0-9]{0,17}$').hasMatch(id)) {
      throw const FormatException();
    }
    final uri = _base.resolve('/art/$id/${cover ? "cover" : "backdrop"}');
    final res =
        await _client.send(http.Request('GET', uri)..followRedirects = false);
    final size = res.contentLength ?? 0;
    if (res.statusCode != 200 ||
        size <= 0 ||
        size > 1024 * 1024 ||
        res.headers['content-type'] != (cover ? 'image/png' : 'image/jpeg')) {
      await res.stream.listen(null).cancel();
      throw const FormatException();
    }
    final bytes = Uint8List(size);
    var offset = 0;
    const timeout = Duration(seconds: 8);
    final clock = Stopwatch()..start();
    await for (final chunk in res.stream.timeout(timeout)) {
      if (clock.elapsed > timeout || offset + chunk.length > size) {
        throw const FormatException();
      }
      bytes.setRange(offset, offset + chunk.length, chunk);
      offset += chunk.length;
    }
    if (offset != size || bytes.first != (cover ? 137 : 255)) {
      throw const FormatException();
    }
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    try {
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        if (descriptor.width != (cover ? 640 : 3840) ||
            descriptor.height != (cover ? 960 : 2160)) {
          throw const FormatException();
        }
        final codec = await descriptor.instantiateCodec(
            targetWidth: width.clamp(1, cover ? 192 : 960));
        try {
          return (await codec.getNextFrame()).image;
        } finally {
          codec.dispose();
        }
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
  }
}

class ArtTile extends StatefulWidget {
  ArtTile(this.source, this.id, this.cover, this.width)
      : super(key: ValueKey((source, id, cover, width)));
  final ReaderArt source;
  final String id;
  final bool cover;
  final int width;
  @override
  State<ArtTile> createState() => _ArtTileState();
}

class _ArtTileState extends State<ArtTile> {
  ui.Image? image;
  @override
  void initState() {
    super.initState();
    widget.source.enqueue(() async {
      if (!mounted) return;
      try {
        final next =
            await widget.source.decode(widget.id, widget.cover, widget.width);
        if (!mounted) {
          next.dispose();
          return;
        }
        setState(() => image = next);
      } catch (_) {
        // Leave the procedural artwork in place on missing or invalid media.
      }
    });
  }

  @override
  void dispose() {
    image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => image == null
      ? const SizedBox.shrink()
      : RawImage(
          key: ValueKey('art-${widget.id}-${widget.cover}'),
          image: image,
          fit: BoxFit.cover);
}
