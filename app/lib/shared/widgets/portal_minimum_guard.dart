import 'dart:async';

import 'package:app/core/constants/app_colors.dart';
import 'package:app/core/window/window_constraints.dart' as window_constraints;
import 'package:flutter/material.dart';

class PortalMinimumGuard extends StatefulWidget {
  const PortalMinimumGuard({
    super.key,
    required this.child,
    this.portalName,
    this.minSize,
  });

  final Widget child;
  final String? portalName;
  final Size? minSize;

  @override
  State<PortalMinimumGuard> createState() => _PortalMinimumGuardState();
}

class _PortalMinimumGuardState extends State<PortalMinimumGuard> {
  @override
  void initState() {
    super.initState();
    _scheduleWindowConstraintSync();
  }

  @override
  void didUpdateWidget(covariant PortalMinimumGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.minSize != widget.minSize) {
      _scheduleWindowConstraintSync();
    }
  }

  void _scheduleWindowConstraintSync() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(window_constraints.applyMinimumWindowSize(widget.minSize));
    });
  }

  @override
  Widget build(BuildContext context) {
    final minSize = widget.minSize;
    if (minSize == null) {
      return widget.child;
    }

    if (window_constraints.supportsWindowConstraints) {
      return widget.child;
    }

    final size = MediaQuery.sizeOf(context);
    final tooNarrow = size.width < minSize.width;
    final tooShort = size.height < minSize.height;

    if (!tooNarrow && !tooShort) {
      return widget.child;
    }

    final missingWidth = tooNarrow ? (minSize.width - size.width).ceil() : 0;
    final missingHeight = tooShort ? (minSize.height - size.height).ceil() : 0;
    final portalName = widget.portalName ?? 'This portal';

    return Scaffold(
      backgroundColor: const Color(0xFFF0F6FA),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFD3E3ED)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x140C2340),
                      blurRadius: 24,
                      offset: Offset(0, 12),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(
                        Icons.open_in_full_rounded,
                        color: AppColors.primary,
                        size: 30,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      '$portalName needs more space',
                      style: const TextStyle(
                        color: Color(0xFF12344D),
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'This portal requires at least 715px width and 700px height. Resize the browser window to continue.',
                      style: TextStyle(
                        color: Colors.blueGrey.shade700,
                        fontSize: 15,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _GuardStat(
                          label: 'Current size',
                          value:
                              '${size.width.floor()} x ${size.height.floor()}',
                        ),
                        _GuardStat(
                          label: 'Required size',
                          value:
                              '${minSize.width.floor()} x ${minSize.height.floor()}',
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7FAFC),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFD7E3EC)),
                      ),
                      child: Text(
                        [
                          if (tooNarrow) 'Add $missingWidth px in width',
                          if (tooShort) 'Add $missingHeight px in height',
                        ].join(' • '),
                        style: const TextStyle(
                          color: Color(0xFF345066),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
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
    );
  }
}

class _GuardStat extends StatelessWidget {
  const _GuardStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAFC),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.blueGrey.shade600,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF12344D),
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
