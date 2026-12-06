import 'package:flutter/material.dart';

/// Collapses [note] into the single line a table cell can show: newlines and
/// trailing whitespace are dropped, blank lines skipped, and an ellipsis marks
/// the truncation. Returns `—` when there is nothing to show.
String singleLineNotePreview(String? note) {
  final trimmed = note?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return '—';
  }
  final normalized = trimmed.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  if (!normalized.contains('\n')) {
    return normalized;
  }
  final lines = normalized
      .split('\n')
      .map((line) => line.trimRight())
      .where((line) => line.trim().isNotEmpty)
      .toList();
  if (lines.isEmpty) {
    return '—';
  }
  if (lines.length == 1) {
    return lines.first;
  }
  return _appendEllipsis(lines.first);
}

/// Renders a two-line note preview that always shows an ellipsis (`…`) when
/// content is truncated—including when truncation happens at an explicit
/// newline, where Flutter's `TextOverflow.ellipsis` otherwise omits it.
class NotePreviewText extends StatelessWidget {
  const NotePreviewText({super.key, required this.note, this.style});

  final String note;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final normalized = note.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    if (!normalized.contains('\n')) {
      return Text(
        normalized,
        style: style,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      );
    }

    final lines = normalized
        .split('\n')
        .map((line) => line.trimRight())
        .where((line) => line.trim().isNotEmpty)
        .toList();
    if (lines.length <= 1) {
      return Text(
        lines.isEmpty ? normalized : lines.first,
        style: style,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // Without a bounded width the painter cannot measure wrapping, so fall
        // back to the best guess the raw lines allow.
        if (!constraints.maxWidth.isFinite) {
          return Text(
            lines.length > 2
                ? '${lines[0]}\n${_appendEllipsis(lines[1])}'
                : '${lines[0]}\n${lines[1]}',
            style: style,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          );
        }

        final effectiveStyle = DefaultTextStyle.of(context).style.merge(style);
        final firstLinePainter = TextPainter(
          text: TextSpan(text: lines.first, style: effectiveStyle),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 2,
        );
        final bool didExceedMaxLines;
        final int lineCount;
        try {
          firstLinePainter.layout(maxWidth: constraints.maxWidth);
          didExceedMaxLines = firstLinePainter.didExceedMaxLines;
          lineCount = firstLinePainter.computeLineMetrics().length;
        } finally {
          // Released on every path so no painter outlives the layout pass.
          firstLinePainter.dispose();
        }

        final String displayText;
        if (didExceedMaxLines) {
          displayText = lines.first;
        } else if (lineCount >= 2) {
          displayText = _appendEllipsis(lines.first);
        } else if (lines.length > 2) {
          displayText = '${lines[0]}\n${_appendEllipsis(lines[1])}';
        } else {
          displayText = '${lines[0]}\n${lines[1]}';
        }

        return Text(
          displayText,
          style: style,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}

String _appendEllipsis(String value) {
  final trimmed = value.trimRight();
  return trimmed.endsWith('…') ? trimmed : '$trimmed…';
}
