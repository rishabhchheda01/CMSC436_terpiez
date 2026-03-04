import 'package:flutter/material.dart';
import 'package:flutter_shaders/flutter_shaders.dart';
import 'package:terpiez/frag_shader.dart';

class ShaderWidget extends StatefulWidget {
  const ShaderWidget({super.key, required this.child});
  final Widget child;

  @override
  State<StatefulWidget> createState() => _ShaderState();
}

class _ShaderState extends State<ShaderWidget> with TickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(seconds: 5),
      vsync: this,
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => ShaderBuilder(
        assetKey: "assets/shaders/shader.frag",
        (context, shader, child) => CustomPaint(
          size: MediaQuery.of(context).size,
          painter: FragShader(shader: shader, t: _controller.value),
          child: child,
        ),
        child: child,
      ),
      child: widget.child,
    );
  }
}
