import 'package:flutter/material.dart';

/// Floating runtime toggle button for [XrayOverlay].
class XrayToggleButton extends StatelessWidget {
  const XrayToggleButton({
    super.key,
    required this.isActive,
    required this.onToggle,
  });

  final bool isActive;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(24),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isActive
                ? const Color(0xFF10B981)
                : const Color(0xFF0F172A).withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color:
                  isActive ? const Color(0xFF34D399) : const Color(0xFF334155),
              width: 1.2,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.28),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                isActive ? Icons.biotech : Icons.biotech_outlined,
                size: 16,
                color: isActive ? const Color(0xFF06281E) : Colors.white,
              ),
              const SizedBox(width: 6),
              Text(
                isActive ? 'X-Ray ON' : 'X-Ray',
                style: TextStyle(
                  color: isActive ? const Color(0xFF06281E) : Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
