import 'dart:io';

import 'package:image/image.dart' as img;

void main() {
  final logoBytes = File('assets/lokalpos.png').readAsBytesSync();
  final logo = img.decodeImage(logoBytes);
  if (logo == null) {
    stderr.writeln('Could not decode assets/lokalpos.png');
    exit(1);
  }

  _writePaddedSplash(
    outputPath: 'assets/splash_logo.png',
    logo: logo,
    canvasSize: 512,
    maxLogoSize: 260,
  );

  _writePaddedSplash(
    outputPath: 'assets/splash_logo_android12.png',
    logo: logo,
    canvasSize: 512,
    maxLogoSize: 200,
  );

  stdout.writeln('Generated splash_logo.png and splash_logo_android12.png');
}

void _writePaddedSplash({
  required String outputPath,
  required img.Image logo,
  required int canvasSize,
  required int maxLogoSize,
}) {
  final canvas = img.Image(width: canvasSize, height: canvasSize);
  img.fill(canvas, color: img.ColorRgb8(255, 255, 255));

  final scaleW = maxLogoSize / logo.width;
  final scaleH = maxLogoSize / logo.height;
  final scale = scaleW < scaleH ? scaleW : scaleH;
  final width = (logo.width * scale).round();
  final height = (logo.height * scale).round();
  final resized = img.copyResize(logo, width: width, height: height);

  img.compositeImage(
    canvas,
    resized,
    dstX: (canvasSize - width) ~/ 2,
    dstY: (canvasSize - height) ~/ 2,
  );

  File(outputPath).writeAsBytesSync(img.encodePng(canvas));
}
