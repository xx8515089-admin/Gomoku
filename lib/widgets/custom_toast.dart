import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

enum ToastType { success, error, warning, info }

class CustomToast {
  static OverlayEntry? _currentOverlayEntry;

  static void show(
    BuildContext context, {
    required String message,
    ToastType type = ToastType.info,
    Duration duration = const Duration(milliseconds: 2500),
  }) {
    if (_currentOverlayEntry != null) {
      try {
        _currentOverlayEntry!.remove();
      } catch (_) {
        // The overlay may already be gone during route changes.
      }
      _currentOverlayEntry = null;
    }

    final overlayState = Overlay.of(context);
    late OverlayEntry overlayEntry;

    overlayEntry = OverlayEntry(
      builder: (context) => _ToastWidget(
        message: message,
        type: type,
        duration: duration,
        onDismiss: () {
          try {
            overlayEntry.remove();
          } catch (_) {
            // Already removed.
          }
          if (_currentOverlayEntry == overlayEntry) {
            _currentOverlayEntry = null;
          }
        },
      ),
    );

    _currentOverlayEntry = overlayEntry;
    overlayState.insert(overlayEntry);
  }

  static void showSuccess(BuildContext context, String message) =>
      show(context, message: message, type: ToastType.success);

  static void showError(BuildContext context, String message) =>
      show(context, message: message, type: ToastType.error);

  static void showWarning(BuildContext context, String message) =>
      show(context, message: message, type: ToastType.warning);

  static void showInfo(BuildContext context, String message) =>
      show(context, message: message, type: ToastType.info);
}

class _ToastWidget extends StatefulWidget {
  final String message;
  final ToastType type;
  final Duration duration;
  final VoidCallback onDismiss;

  const _ToastWidget({
    required this.message,
    required this.type,
    required this.duration,
    required this.onDismiss,
  });

  @override
  State<_ToastWidget> createState() => _ToastWidgetState();
}

class _ToastWidgetState extends State<_ToastWidget>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final AnimationController _progressController;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;
  late final Animation<Offset> _slideAnimation;

  static const _surface = Color(0xFF171A23);
  static const _surfaceHigh = Color(0xFF202431);
  static const _textPrimary = Color(0xFFF4F7FB);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      reverseDuration: const Duration(milliseconds: 190),
    );

    _progressController = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    _scaleAnimation = Tween<double>(
      begin: 0.96,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -0.45),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    _progressController.addStatusListener((status) {
      if (status == AnimationStatus.dismissed && mounted) {
        _controller.reverse().then((_) {
          widget.onDismiss();
        });
      }
    });

    _controller.forward().then((_) {
      if (mounted) {
        _progressController.reverse(from: 1);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _progressController.dispose();
    super.dispose();
  }

  _ToastVisuals get _visuals {
    return switch (widget.type) {
      ToastType.success => const _ToastVisuals(
        title: '操作成功',
        icon: Icons.check_circle_rounded,
        color: Color(0xFF34D399),
      ),
      ToastType.error => const _ToastVisuals(
        title: '出现错误',
        icon: Icons.cancel_rounded,
        color: Color(0xFFFB7185),
      ),
      ToastType.warning => const _ToastVisuals(
        title: '注意',
        icon: Icons.warning_rounded,
        color: Color(0xFFFBBF24),
      ),
      ToastType.info => const _ToastVisuals(
        title: '提示',
        icon: Icons.info_rounded,
        color: Color(0xFF22D3EE),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final visuals = _visuals;

    return IgnorePointer(
      child: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: SlideTransition(
              position: _slideAnimation,
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: ScaleTransition(
                  scale: _scaleAnimation,
                  child: Material(
                    color: Colors.transparent,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: _surface.withValues(alpha: 0.93),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: visuals.color.withValues(alpha: 0.36),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: visuals.color.withValues(alpha: 0.18),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.38),
                                  blurRadius: 22,
                                  offset: const Offset(0, 12),
                                ),
                              ],
                            ),
                            child: Stack(
                              children: [
                                Positioned(
                                  left: 0,
                                  top: 0,
                                  bottom: 0,
                                  child: Container(
                                    width: 4,
                                    color: visuals.color,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    13,
                                    16,
                                    15,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      _ToastIcon(visuals: visuals),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              visuals.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: visuals.color,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w900,
                                                letterSpacing: 0,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              widget.message,
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: _textPrimary,
                                                fontSize: 13,
                                                height: 1.32,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: 0,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  child: AnimatedBuilder(
                                    animation: _progressController,
                                    builder: (context, child) {
                                      return Align(
                                        alignment: Alignment.bottomLeft,
                                        child: FractionallySizedBox(
                                          widthFactor:
                                              _progressController.value,
                                          child: child,
                                        ),
                                      );
                                    },
                                    child: Container(
                                      height: 3,
                                      decoration: BoxDecoration(
                                        color: visuals.color,
                                        boxShadow: [
                                          BoxShadow(
                                            color: visuals.color,
                                            blurRadius: 8,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToastIcon extends StatelessWidget {
  final _ToastVisuals visuals;

  const _ToastIcon({required this.visuals});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: _ToastWidgetState._surfaceHigh.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: visuals.color.withValues(alpha: 0.34)),
      ),
      child: Icon(visuals.icon, color: visuals.color, size: 22),
    );
  }
}

class _ToastVisuals {
  final String title;
  final IconData icon;
  final Color color;

  const _ToastVisuals({
    required this.title,
    required this.icon,
    required this.color,
  });
}
