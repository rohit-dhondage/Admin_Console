import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../config/admin_env.dart';

/// Reusable inactivity tracker that triggers [onTimeout] after [duration]
/// (default: 15 minutes) with no pointer or keyboard activity.
class IdleTimeoutController {
  IdleTimeoutController({
    this.duration = AdminSecurityConstants.idleTimeout,
    required this.onTimeout,
  });

  final Duration duration;
  final VoidCallback onTimeout;
  Timer? _timer;
  bool _active = false;

  void start() {
    _active = true;
    reset();
  }

  void reset() {
    if (!_active) return;
    _timer?.cancel();
    _timer = Timer(duration, () {
      if (_active) {
        _active = false;
        onTimeout();
      }
    });
  }

  void stop() {
    _active = false;
    _timer?.cancel();
    _timer = null;
  }

  void dispose() => stop();
}

/// Wraps authenticated screens to detect user activity and enforce the
/// 15-minute inactivity sign-out rule.
class IdleTimeoutGuard extends StatefulWidget {
  const IdleTimeoutGuard({
    super.key,
    required this.enabled,
    required this.onTimeout,
    required this.child,
    this.duration = AdminSecurityConstants.idleTimeout,
  });

  final bool enabled;
  final VoidCallback onTimeout;
  final Widget child;
  final Duration duration;

  @override
  State<IdleTimeoutGuard> createState() => _IdleTimeoutGuardState();
}

class _IdleTimeoutGuardState extends State<IdleTimeoutGuard> {
  late IdleTimeoutController _controller;

  @override
  void initState() {
    super.initState();
    _controller = IdleTimeoutController(
      duration: widget.duration,
      onTimeout: widget.onTimeout,
    );
    if (widget.enabled) _controller.start();
  }

  @override
  void didUpdateWidget(covariant IdleTimeoutGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled && !oldWidget.enabled) {
      _controller.start();
    } else if (!widget.enabled && oldWidget.enabled) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _controller.reset(),
      onPointerMove: (_) => _controller.reset(),
      onPointerHover: (_) => _controller.reset(),
      child: Focus(
        onKeyEvent: (_, _) {
          _controller.reset();
          return KeyEventResult.ignored;
        },
        child: widget.child,
      ),
    );
  }
}
