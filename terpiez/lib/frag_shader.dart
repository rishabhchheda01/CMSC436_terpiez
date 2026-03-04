import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';

class FragShader extends CustomPainter {
  FragShader({required this.shader, required this.t});

  FragmentShader shader;
  double t;

  final int start = DateTime.now().microsecondsSinceEpoch;
  double get current =>
      1.0 * (DateTime.now().microsecondsSinceEpoch - start) / 1000;

  @override
  void paint(Canvas canvas, Size size) {
    var c = Colors.lime;
    shader.setFloat(0, size.width);
    shader.setFloat(1, size.height);
    shader.setFloat(2, t * pi);
    shader.setFloat(3, c.r);
    shader.setFloat(4, c.g);
    shader.setFloat(5, c.b);
    shader.setFloat(6, c.a);

    final paint = Paint()..shader = shader;
    canvas.drawRect(Rect.fromLTWH(0.0, 0.0, size.width, size.height), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
