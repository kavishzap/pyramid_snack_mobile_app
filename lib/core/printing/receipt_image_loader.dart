import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../utils/image_bytes_utils.dart';
import '../../features/menu/presentation/widgets/product_image.dart';

class ReceiptImageLoader {
  ReceiptImageLoader._();

  static Future<Uint8List?> loadBytes(String? source) async {
    if (source == null || source.trim().isEmpty) return null;

    final value = source.trim();

    final file = File(value);
    if (await file.exists()) {
      return file.readAsBytes();
    }

    if (ProductImage.isNetworkUrl(value)) {
      return _fetchUrl(value);
    }

    final decoded = ImageBytesUtils.decodeBase64Image(value);
    if (decoded != null && decoded.isNotEmpty) {
      return decoded;
    }

    if (value.startsWith('/') || value.contains('supabase')) {
      return _fetchUrl(value);
    }

    return null;
  }

  static Future<Uint8List?> _fetchUrl(String url) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) return null;

      final bytes = <int>[];
      await for (final chunk in response) {
        bytes.addAll(chunk);
      }
      return bytes.isEmpty ? null : Uint8List.fromList(bytes);
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  static img.Image? prepareForPrint(Uint8List bytes) {
    img.Image? decoded = img.decodeImage(bytes);
    decoded ??= img.decodeJpg(bytes);
    decoded ??= img.decodePng(bytes);
    if (decoded == null) return null;

    var working = img.Image.from(decoded);

    final hasAlpha = working.numChannels == 2 || working.numChannels == 4;
    if (hasAlpha) {
      final flattened = img.Image(width: working.width, height: working.height);
      img.fill(flattened, color: img.ColorRgb8(255, 255, 255));
      img.compositeImage(flattened, working);
      working = flattened;
    }

    working = img.grayscale(working);

    // 80mm paper is ~576 dots; keep a multiple of 8 for ESC/POS raster.
    const targetWidth = 384;
    if (working.width != targetWidth) {
      working = img.copyResize(
        working,
        width: targetWidth,
        interpolation: img.Interpolation.average,
      );
    }

    return working;
  }
}
