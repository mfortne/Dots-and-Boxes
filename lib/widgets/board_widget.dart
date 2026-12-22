import 'dart:math';

import 'package:flutter/material.dart';

import '../logic/game_engine.dart';
import '../models/game_models.dart';

class BoardWidget extends StatefulWidget {
  final GameEngine engine;
  final PlayerConfig player1;
  final PlayerConfig player2;
  final bool enabled;
  final Edge? hintEdge;
  final ValueChanged<Edge> onEdgeTap;

  const BoardWidget({
    super.key,
    required this.engine,
    required this.player1,
    required this.player2,
    required this.enabled,
    required this.onEdgeTap,
    this.hintEdge,
  });

  @override
  State<BoardWidget> createState() => _BoardWidgetState();
}

class _BoardWidgetState extends State<BoardWidget> {
  Edge? _hoveredEdge;

  /// Computes a generous nearest-edge hit test so tapping with a finger is effortless.
  Edge? _findNearestEdge(Offset localPos, Size size) {
    final rows = widget.engine.rows;
    final cols = widget.engine.cols;
    final padding = _boardPadding(size);
    final cellSize = _cellSize(size, padding);
    final origin = _boardOrigin(size, cellSize);

    final maxDist = max(cellSize * 0.48, 22.0);
    Edge? bestEdge;
    double bestDist = double.infinity;

    // Check horizontal edges
    for (int r = 0; r <= rows; r++) {
      for (int c = 0; c < cols; c++) {
        if (widget.engine.horizontalEdges[r][c] != 0) continue;
        final x1 = origin.dx + c * cellSize;
        final x2 = x1 + cellSize;
        final y = origin.dy + r * cellSize;
        final dist = _distanceToSegment(localPos, Offset(x1, y), Offset(x2, y));
        if (dist < bestDist && dist <= maxDist) {
          bestDist = dist;
          bestEdge = Edge(isHorizontal: true, row: r, col: c);
        }
      }
    }

    // Check vertical edges
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c <= cols; c++) {
        if (widget.engine.verticalEdges[r][c] != 0) continue;
        final x = origin.dx + c * cellSize;
        final y1 = origin.dy + r * cellSize;
        final y2 = y1 + cellSize;
        final dist = _distanceToSegment(localPos, Offset(x, y1), Offset(x, y2));
        if (dist < bestDist && dist <= maxDist) {
          bestDist = dist;
          bestEdge = Edge(isHorizontal: false, row: r, col: c);
        }
      }
    }

    return bestEdge;
  }

  double _boardPadding(Size size) {
    final minDim = min(size.width, size.height);
    return max(16.0, min(28.0, minDim * 0.06));
  }

  double _cellSize(Size size, double padding) {
    final availW = max(1.0, size.width - padding * 2);
    final availH = max(1.0, size.height - padding * 2);
    return min(availW / widget.engine.cols, availH / widget.engine.rows);
  }

  Offset _boardOrigin(Size size, double cellSize) {
    final boardW = widget.engine.cols * cellSize;
    final boardH = widget.engine.rows * cellSize;
    return Offset((size.width - boardW) / 2, (size.height - boardH) / 2);
  }

  double _distanceToSegment(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final ap = p - a;
    final lenSq = ab.dx * ab.dx + ab.dy * ab.dy;
    if (lenSq == 0) return ap.distance;
    final t = ((ap.dx * ab.dx + ap.dy * ab.dy) / lenSq).clamp(0.0, 1.0);
    final proj = Offset(a.dx + t * ab.dx, a.dy + t * ab.dy);
    return (p - proj).distance;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final isDark = Theme.of(context).brightness == Brightness.dark;

        return MouseRegion(
          onHover: (event) {
            if (!widget.enabled) {
              if (_hoveredEdge != null) setState(() => _hoveredEdge = null);
              return;
            }
            final edge = _findNearestEdge(event.localPosition, size);
            if (edge != _hoveredEdge) {
              setState(() => _hoveredEdge = edge);
            }
          },
          onExit: (_) {
            if (_hoveredEdge != null) setState(() => _hoveredEdge = null);
          },
          cursor: widget.enabled && _hoveredEdge != null
              ? SystemMouseCursors.click
              : SystemMouseCursors.basic,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) {
              if (!widget.enabled) return;
              final edge = _findNearestEdge(details.localPosition, size);
              if (edge != null) {
                widget.onEdgeTap(edge);
              }
            },
            child: CustomPaint(
              size: size,
              painter: _BoardPainter(
                engine: widget.engine,
                player1: widget.player1,
                player2: widget.player2,
                hoveredEdge: widget.enabled ? _hoveredEdge : null,
                hintEdge: widget.hintEdge,
                isDark: isDark,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BoardPainter extends CustomPainter {
  final GameEngine engine;
  final PlayerConfig player1;
  final PlayerConfig player2;
  final Edge? hoveredEdge;
  final Edge? hintEdge;
  final bool isDark;

  _BoardPainter({
    required this.engine,
    required this.player1,
    required this.player2,
    required this.hoveredEdge,
    required this.hintEdge,
    required this.isDark,
  });

  Color _colorForPlayer(int player) {
    return player == 1 ? player1.color : player2.color;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final minDim = min(size.width, size.height);
    final padding = max(16.0, min(28.0, minDim * 0.06));
    final availW = max(1.0, size.width - padding * 2);
    final availH = max(1.0, size.height - padding * 2);
    final cellSize = min(availW / engine.cols, availH / engine.rows);
    final boardW = engine.cols * cellSize;
    final boardH = engine.rows * cellSize;
    final origin = Offset((size.width - boardW) / 2, (size.height - boardH) / 2);

    final lineThickness = (cellSize * 0.13).clamp(2.5, 9.0);
    final dotRadius = (cellSize * 0.11).clamp(2.5, 8.5);

    // 1. Draw claimed box fills
    for (int r = 0; r < engine.rows; r++) {
      for (int c = 0; c < engine.cols; c++) {
        final owner = engine.boxes[r][c];
        if (owner == 0) continue;
        final color = _colorForPlayer(owner);
        final rect = Rect.fromLTWH(
          origin.dx + c * cellSize + lineThickness * 0.3,
          origin.dy + r * cellSize + lineThickness * 0.3,
          cellSize - lineThickness * 0.6,
          cellSize - lineThickness * 0.6,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(cellSize * 0.12)),
          Paint()..color = color.withValues(alpha: isDark ? 0.32 : 0.22),
        );

        // Draw initials inside the box if it's big enough to read clearly
        if (cellSize >= 26) {
          final initials = owner == 1 ? player1.initials : player2.initials;
          final tp = TextPainter(
            text: TextSpan(
              text: initials,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: (cellSize * 0.34).clamp(9.0, 22.0),
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(
            canvas,
            Offset(
              origin.dx + c * cellSize + (cellSize - tp.width) / 2,
              origin.dy + r * cellSize + (cellSize - tp.height) / 2,
            ),
          );
        }
      }
    }

    // 2. Draw subtle guide lines for unclaimed edges
    final guidePaint = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.10)
          : Colors.black.withValues(alpha: 0.08)
      ..strokeWidth = max(1.0, lineThickness * 0.45)
      ..strokeCap = StrokeCap.round;

    for (int r = 0; r <= engine.rows; r++) {
      for (int c = 0; c < engine.cols; c++) {
        if (engine.horizontalEdges[r][c] == 0) {
          final p1 = Offset(origin.dx + c * cellSize, origin.dy + r * cellSize);
          final p2 = Offset(p1.dx + cellSize, p1.dy);
          canvas.drawLine(p1, p2, guidePaint);
        }
      }
    }
    for (int r = 0; r < engine.rows; r++) {
      for (int c = 0; c <= engine.cols; c++) {
        if (engine.verticalEdges[r][c] == 0) {
          final p1 = Offset(origin.dx + c * cellSize, origin.dy + r * cellSize);
          final p2 = Offset(p1.dx, p1.dy + cellSize);
          canvas.drawLine(p1, p2, guidePaint);
        }
      }
    }

    // 3. Draw hint edge if active
    if (hintEdge != null && !engine.isEdgeClaimed(hintEdge!)) {
      _drawEdge(
        canvas,
        origin,
        cellSize,
        hintEdge!,
        Colors.amber.shade600,
        lineThickness * 1.25,
      );
    }

    // 4. Draw hover preview edge
    if (hoveredEdge != null && !engine.isEdgeClaimed(hoveredEdge!)) {
      _drawEdge(
        canvas,
        origin,
        cellSize,
        hoveredEdge!,
        _colorForPlayer(engine.currentPlayer).withValues(alpha: 0.45),
        lineThickness * 1.05,
      );
    }

    // 5. Draw claimed edges
    final last = engine.lastEdge;
    for (int r = 0; r <= engine.rows; r++) {
      for (int c = 0; c < engine.cols; c++) {
        final owner = engine.horizontalEdges[r][c];
        if (owner == 0) continue;
        final edge = Edge(isHorizontal: true, row: r, col: c);
        final isLast = edge == last;
        _drawEdge(
          canvas,
          origin,
          cellSize,
          edge,
          _colorForPlayer(owner),
          isLast ? lineThickness * 1.35 : lineThickness,
        );
      }
    }
    for (int r = 0; r < engine.rows; r++) {
      for (int c = 0; c <= engine.cols; c++) {
        final owner = engine.verticalEdges[r][c];
        if (owner == 0) continue;
        final edge = Edge(isHorizontal: false, row: r, col: c);
        final isLast = edge == last;
        _drawEdge(
          canvas,
          origin,
          cellSize,
          edge,
          _colorForPlayer(owner),
          isLast ? lineThickness * 1.35 : lineThickness,
        );
      }
    }

    // 6. Draw dots on top
    final dotPaint = Paint()
      ..color = isDark ? const Color(0xFFE5E7EB) : const Color(0xFF1F2937);
    for (int r = 0; r <= engine.rows; r++) {
      for (int c = 0; c <= engine.cols; c++) {
        canvas.drawCircle(
          Offset(origin.dx + c * cellSize, origin.dy + r * cellSize),
          dotRadius,
          dotPaint,
        );
      }
    }
  }

  void _drawEdge(
    Canvas canvas,
    Offset origin,
    double cellSize,
    Edge edge,
    Color color,
    double strokeWidth,
  ) {
    final p1 = Offset(origin.dx + edge.col * cellSize, origin.dy + edge.row * cellSize);
    final p2 = edge.isHorizontal
        ? Offset(p1.dx + cellSize, p1.dy)
        : Offset(p1.dx, p1.dy + cellSize);
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(p1, p2, paint);
  }

  @override
  bool shouldRepaint(covariant _BoardPainter oldDelegate) => true;
}
