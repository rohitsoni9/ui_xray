import 'package:flutter/material.dart';

/// Draws a live highlight bounding box around the inspected widget.
class XrayBoundingBox extends StatelessWidget {
  const XrayBoundingBox({
    super.key,
    required this.rect,
    required this.widgetType,
    this.hasProvenance = false,
  });

  final Rect rect;
  final String widgetType;
  final bool hasProvenance;

  @override
  Widget build(BuildContext context) {
    final Color accent =
        hasProvenance ? const Color(0xFF10B981) : const Color(0xFF38BDF8);

    return Positioned(
      left: rect.left,
      top: rect.top,
      width: rect.width.clamp(2.0, double.infinity),
      height: rect.height.clamp(2.0, double.infinity),
      child: IgnorePointer(
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Container(
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                border: Border.all(
                  color: accent,
                  width: 1.75,
                ),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Positioned(
              left: 0,
              top: rect.top > 24 ? -20 : rect.height + 2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '$widgetType · ${rect.width.round()}×${rect.height.round()}',
                  style: const TextStyle(
                    color: Color(0xFF090D16),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
