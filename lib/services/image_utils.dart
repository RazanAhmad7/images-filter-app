import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as image_lib;
import 'package:photofilters/photofilters.dart';

class ImageUtils {
  ImageUtils._();

  static Future<Uint8List> generateThumbnailBytes(
    Uint8List originalBytes, {
    int maxSide = 200,
  }) async {
    return compute<_ThumbParams, Uint8List>(
        _thumbIsolate, _ThumbParams(originalBytes, maxSide));
  }

  static Future<Uint8List> applyFilterToBytes(
    Uint8List sourceBytes,
    Filter filter,
  ) async {
    return compute<_FilterParams, Uint8List>(
      _filterIsolate,
      _FilterParams(sourceBytes, filter.name),
    );
  }
}

class _ThumbParams {
  const _ThumbParams(this.bytes, this.maxSide);
  final Uint8List bytes;
  final int maxSide;
}

Uint8List _thumbIsolate(_ThumbParams params) {
  final image_lib.Image? decoded = image_lib.decodeImage(params.bytes);
  if (decoded == null) return Uint8List(0);

  final int width = decoded.width;
  final int height = decoded.height;

  final double scale =
      width >= height ? params.maxSide / width : params.maxSide / height;

  final int targetW = (width * scale).clamp(1, params.maxSide).round();
  final int targetH = (height * scale).clamp(1, params.maxSide).round();

  final image_lib.Image resized = image_lib.copyResize(
    decoded,
    width: targetW,
    height: targetH,
    interpolation: image_lib.Interpolation.average,
  );

  return Uint8List.fromList(image_lib.encodeJpg(resized, quality: 85));
}

class _FilterParams {
  const _FilterParams(this.bytes, this.filterName);
  final Uint8List bytes;
  final String filterName;
}

Uint8List _filterIsolate(_FilterParams params) {
  final image_lib.Image? decoded = image_lib.decodeImage(params.bytes);
  if (decoded == null) return Uint8List(0);

  // Resolve filter by name to avoid sending complex objects across isolates
  Filter? filter;
  try {
    filter = presetFiltersList.firstWhere((f) => f.name == params.filterName);
  } catch (_) {
    filter = presetFiltersList.isNotEmpty ? presetFiltersList.first : null;
  }

  final int width = decoded.width;
  final int height = decoded.height;
  // Obtain RGBA byte buffer (image v3 style)
  final Uint8List pixels = decoded.getBytes(format: image_lib.Format.rgba);

  // Apply filter mutating the pixels buffer
  if (filter != null) {
    filter.apply(pixels, width, height);
  }

  // Reconstruct image from mutated pixels
  final image_lib.Image out = image_lib.Image.fromBytes(
    width,
    height,
    pixels,
    format: image_lib.Format.rgba,
  );
  return Uint8List.fromList(image_lib.encodeJpg(out, quality: 92));
}
