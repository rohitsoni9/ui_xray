import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/xray_models.dart';

/// Sleek floating inspector card showing API provenance, UI metadata, and
/// one-click copy actions.
class XrayInspectorCard extends StatefulWidget {
  const XrayInspectorCard({
    super.key,
    required this.result,
    required this.viewportSize,
    required this.isPinned,
    required this.onClose,
  });

  final WidgetInspectionResult result;
  final Size viewportSize;
  final bool isPinned;
  final VoidCallback onClose;

  @override
  State<XrayInspectorCard> createState() => _XrayInspectorCardState();
}

class _XrayInspectorCardState extends State<XrayInspectorCard> {
  String? _copiedLabel;
  Timer? _copyTimer;
  bool _showOtherMatches = false;

  @override
  void dispose() {
    _copyTimer?.cancel();
    super.dispose();
  }

  Future<void> _copyToClipboard(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) {
      return;
    }
    _copyTimer?.cancel();
    setState(() {
      _copiedLabel = label;
    });
    _copyTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _copiedLabel = null;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const double cardWidth = 340;
    const double margin = 12;
    final double maxCardWidth =
        (widget.viewportSize.width - margin * 2).clamp(240, cardWidth);
    final double maxCardHeight =
        (widget.viewportSize.height * 0.56).clamp(220, 460);

    final Rect box = widget.result.boundingBox;
    double left = box.left;
    if (left + maxCardWidth + margin > widget.viewportSize.width) {
      left = widget.viewportSize.width - maxCardWidth - margin;
    }
    if (left < margin) {
      left = margin;
    }

    final bool showBelow =
        box.bottom + 12 + maxCardHeight <= widget.viewportSize.height - margin;
    double top = showBelow
        ? box.bottom + 12
        : (box.top - maxCardHeight - 12).clamp(
            margin,
            (widget.viewportSize.height - maxCardHeight - margin)
                .clamp(margin, double.infinity),
          );
    if (top < margin) {
      top = margin;
    }

    final WidgetInspectionResult result = widget.result;
    final ProvenanceMatch? primaryMatch = result.provenanceMatches.isNotEmpty
        ? result.provenanceMatches.first
        : null;

    return Positioned(
      left: left,
      top: top,
      width: maxCardWidth,
      child: Container(
        constraints: BoxConstraints(maxHeight: maxCardHeight),
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A).withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: const Color(0xFF334155),
            width: 1,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: const Color(0xFF000000).withValues(alpha: 0.42),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _buildHeader(result),
                const SizedBox(height: 10),
                _buildProvenanceSection(result, primaryMatch),
                const SizedBox(height: 10),
                _buildUiMetadataSection(result),
                const SizedBox(height: 10),
                _buildCopyActions(result, primaryMatch),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(WidgetInspectionResult result) {
    final String? source = result.formattedSourceLocation;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
                color: const Color(0xFF38BDF8).withValues(alpha: 0.5)),
          ),
          child: Text(
            result.widgetType,
            style: const TextStyle(
              color: Color(0xFF38BDF8),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              decoration: TextDecoration.none,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (source != null)
                Text(
                  source,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFCBD5E1),
                    fontSize: 11,
                    fontFamily: 'monospace',
                    decoration: TextDecoration.none,
                  ),
                ),
              if (widget.isPinned)
                const Text(
                  'Pinned · Tap elsewhere or close',
                  style: TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 10,
                    decoration: TextDecoration.none,
                  ),
                ),
            ],
          ),
        ),
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: widget.onClose,
            child: const Padding(
              padding: EdgeInsets.all(2),
              child: Text(
                '✕',
                style: TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  height: 1,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProvenanceSection(
    WidgetInspectionResult result,
    ProvenanceMatch? primaryMatch,
  ) {
    if (primaryMatch == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B).withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Text(
          'No API provenance match found for this element.',
          style: TextStyle(
            color: Color(0xFF94A3B8),
            fontSize: 11,
            decoration: TextDecoration.none,
          ),
        ),
      );
    }

    final ProvenanceEntry entry = primaryMatch.entry;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: primaryMatch.isPartial
              ? const Color(0xFFF59E0B).withValues(alpha: 0.45)
              : const Color(0xFF10B981).withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              _pill(
                entry.method,
                const Color(0xFF10B981),
                const Color(0xFF052E16),
              ),
              const SizedBox(width: 6),
              if (entry.statusCode != null)
                _pill(
                  '${entry.statusCode}',
                  const Color(0xFF334155),
                  const Color(0xFFE2E8F0),
                ),
              if (entry.durationMs != null) ...<Widget>[
                const SizedBox(width: 6),
                _pill(
                  '${entry.durationMs}ms',
                  const Color(0xFF0F172A),
                  const Color(0xFF94A3B8),
                ),
              ],
              const Spacer(),
              if (primaryMatch.isPartial)
                _pill(
                  '~Partial Match',
                  const Color(0xFFF59E0B).withValues(alpha: 0.2),
                  const Color(0xFFFBBF24),
                )
              else
                Text(
                  _formatTimestamp(entry.timestamp),
                  style: const TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 10,
                    decoration: TextDecoration.none,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            entry.path.isNotEmpty
                ? '${entry.baseUrl}${entry.path}'
                : entry.fullUrl,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFFFFFFFF),
              fontSize: 11,
              fontFamily: 'monospace',
              decoration: TextDecoration.none,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              const Text(
                'KEY ',
                style: TextStyle(
                  color: Color(0xFF64748B),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.none,
                ),
              ),
              Expanded(
                child: Text(
                  entry.jsonPath,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF34D399),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'monospace',
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ],
          ),
          if (primaryMatch.isPartial) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              'Raw: ${entry.rawValue} · ${_formatTimestamp(entry.timestamp)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 10,
                decoration: TextDecoration.none,
              ),
            ),
          ],
          if (result.provenanceMatches.length > 1) ...<Widget>[
            const SizedBox(height: 8),
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _showOtherMatches = !_showOtherMatches;
                  });
                },
                child: Row(
                  children: <Widget>[
                    Text(
                      _showOtherMatches ? '▴' : '▾',
                      style: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 11,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Other matches (${result.provenanceMatches.length - 1})',
                      style: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_showOtherMatches) ...<Widget>[
              const SizedBox(height: 6),
              for (final ProvenanceMatch alt
                  in result.provenanceMatches.skip(1))
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '${alt.entry.method} ${alt.entry.path.isNotEmpty ? alt.entry.path : alt.entry.fullUrl} → ${alt.entry.jsonPath}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFCBD5E1),
                      fontSize: 10,
                      fontFamily: 'monospace',
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildUiMetadataSection(WidgetInspectionResult result) {
    final List<Widget> rows = <Widget>[];

    if (result.displayValue != null && result.displayValue!.isNotEmpty) {
      rows.add(_metaRow('Value', result.displayValue!));
    }

    if (result.textStyle != null) {
      final TextStyle style = result.textStyle!;
      final String fontDesc = <String>[
        if (style.fontFamily != null) style.fontFamily!,
        if (style.fontSize != null) '${style.fontSize!.toStringAsFixed(1)}px',
        if (style.fontWeight != null) 'w${style.fontWeight!.value}',
      ].join(' · ');
      if (fontDesc.isNotEmpty) {
        rows.add(_metaRow('Style', fontDesc));
      }
      if (style.color != null) {
        rows.add(_colorMetaRow('Color', style.color!));
      }
    }

    if (result.iconCodePoint != null) {
      final String hex =
          '0x${result.iconCodePoint!.toRadixString(16).toUpperCase()}';
      rows.add(_metaRow('CodePoint', hex));
      if (result.iconFontFamily != null) {
        rows.add(_metaRow('IconFont', result.iconFontFamily!));
      }
    }

    if (result.imageSource != null) {
      rows.add(_metaRow('Source', result.imageSource!));
    }

    if (rows.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: rows,
      ),
    );
  }

  Widget _buildCopyActions(
    WidgetInspectionResult result,
    ProvenanceMatch? primaryMatch,
  ) {
    final String? rawValue = result.displayValue ??
        primaryMatch?.entry.rawValue ??
        result.imageSource;
    final String? sourceLocation = result.formattedSourceLocation;

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: <Widget>[
        if (primaryMatch != null)
          _copyButton(
            label: 'Copy Key Path',
            value: primaryMatch.entry.jsonPath,
          ),
        if (primaryMatch != null)
          _copyButton(
            label: 'Copy Endpoint',
            value: primaryMatch.entry.fullUrl,
          ),
        if (primaryMatch != null)
          _copyButton(
            label: 'Copy cURL',
            value:
                'curl -X ${primaryMatch.entry.method} "${primaryMatch.entry.fullUrl}"',
          ),
        if (sourceLocation != null)
          _copyButton(
            label: 'Copy Source',
            value: sourceLocation,
          ),
        if (rawValue != null && rawValue.isNotEmpty)
          _copyButton(
            label: 'Copy Value',
            value: rawValue,
          ),
      ],
    );
  }

  Widget _copyButton({required String label, required String value}) {
    final bool isCopied = _copiedLabel == label;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => _copyToClipboard(label, value),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: isCopied ? const Color(0xFF065F46) : const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color:
                  isCopied ? const Color(0xFF10B981) : const Color(0xFF334155),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                isCopied ? '✓' : '⎘',
                style: TextStyle(
                  color: isCopied
                      ? const Color(0xFF34D399)
                      : const Color(0xFFCBD5E1),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  height: 1,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                isCopied ? 'Copied' : label,
                style: TextStyle(
                  color: isCopied
                      ? const Color(0xFF34D399)
                      : const Color(0xFFE2E8F0),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metaRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 68,
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 10.5,
                decoration: TextDecoration.none,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFE2E8F0),
                fontSize: 10.5,
                fontFamily: 'monospace',
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _colorMetaRow(String label, Color color) {
    final String hex =
        '#${color.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 68,
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 10.5,
                decoration: TextDecoration.none,
              ),
            ),
          ),
          Container(
            width: 11,
            height: 11,
            margin: const EdgeInsets.only(right: 6),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
              border: Border.all(color: const Color(0x3DFFFFFF)),
            ),
          ),
          Text(
            hex,
            style: const TextStyle(
              color: Color(0xFFE2E8F0),
              fontSize: 10.5,
              fontFamily: 'monospace',
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          decoration: TextDecoration.none,
        ),
      ),
    );
  }

  String _formatTimestamp(DateTime dt) {
    final String hh = dt.hour.toString().padLeft(2, '0');
    final String mm = dt.minute.toString().padLeft(2, '0');
    final String ss = dt.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }
}
