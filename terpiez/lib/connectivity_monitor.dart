import 'dart:async';
import 'package:flutter/material.dart';
import 'package:terpiez/redis_controller.dart';

class ConnectivityMonitor extends ChangeNotifier {
  final RedisController redisController;
  final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey;
  bool isConnected = false;
  bool? _previousState;
  Timer? _monitorTimer;

  ConnectivityMonitor({
    required this.redisController,
    required this.scaffoldMessengerKey,
  });

  void startMonitoring() {
    _performProbe(); // Initial probe
    _monitorTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      _performProbe();
    });
  }

  Future<void> _performProbe() async {
    try {
      isConnected = await redisController.probeConnection();
    } catch (_) {
      isConnected = false;
    }

    // Check if state changed
    if (_previousState != null && _previousState != isConnected) {
      _notifyStateChange();
    }
    _previousState = isConnected;
    notifyListeners();
  }

  void _notifyStateChange() {
    final messenger = scaffoldMessengerKey.currentState;
    if (messenger == null) return;

    final message = isConnected ? "Connection restored" : "Connection lost";

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 3),
          backgroundColor: isConnected ? Colors.green : Colors.red,
        ),
      );
  }

  @override
  void dispose() {
    _monitorTimer?.cancel();
    super.dispose();
  }
}
