import 'dart:math';

import 'package:flutter/material.dart';

import '../logic/game_engine.dart';
import '../models/game_models.dart';

/// Shared geometry helper so hit-testing and painting always use the exact same coordinates.
class BoardGeometry {
  final Size size;
  final int rows;
  final int cols;
  final double padding;
  final double cellSize;
  final Offset origin;

  BoardGeometry._({
    required this.size,
    required this.rows,
    required this.cols,
    required this.padding,
    required this.cellSize,
    required this.origin,
  });

  factory BoardGeometry.compute(Size size, int rows, int cols) {
    final minDim = min(size.width, size.height);
    final padding = max(16.0, min(28.0, minDim * 0.06));
    final availW = max(1.0, size.width - padding * 2);
    final availH = max(1.0, size.height - padding * 2);
    final cellSize = min(availW / cols, availH / rows);
    final boardW = cols * cellSize;
    final boardH = rows * cellSize;
    final origin = Offset((size.width - boardW) / 2, (size.height - boardH) / 2);

    return BoardGeometry._(
      size: size,
      rows: rows,
      cols: cols,
      padding: padding,
      cellSize: cellSize,
      origin: origin,
    );
  }

  double get maxHitDistance => cellSize * 0.48;
  double get lineThickness => (cellSize * 0.13).clamp(2.5, 9.0);
  double get dotRadius => (cellSize * 0.11).clamp(2.5, 8.5);
}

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

  /// Computes a generous nearest-edge hit test using shared [BoardGeometry].
  Edge? _findNearestEdge(Offset localPos, Size size) {
    final rows = widget.engine.rows;
    final cols = widget.engine.cols;
    final geo = BoardGeometry.compute(size, rows, cols);
    final maxDist = geo.maxHitDistance;

    Edge? bestEdge;
    double bestDist = double.infinity;

    for (int r = 0; r <= rows; r++) {
      for (int c = 0; c < cols; c++) {
        if (widget.engine.horizontalEdges[r][c] != 0) continue;
        final x1 = geo.origin.dx + c * geo.cellSize;
        final x2 = x1 + geo.cellSize;
        final y = geo.origin.dy + r * geo.cellSize;
        final dist = _distanceToSegment(localPos, Offset(x1, y), Offset(x2, y));
        if (dist < bestDist && dist <= maxDist) {
          bestDist = dist;
          bestEdge = Edge(isHorizontal: true, row: r, col: c);
        }
      }
    }

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c <= cols; c++) {
        if (widget.engine.verticalEdges[r][c] != 0) continue;
        final x = geo.origin.dx + c * geo.cellSize;
        final y1 = geo.origin.dy + r * geo.cellSize;
        final y2 = y1 + geo.cellSize;
        final dist = _distanceToSegment(localPos, Offset(x, y1), Offset(x, y2));
        if (dist < bestDist && dist <= maxDist) {
          bestDist = dist;
          bestEdge = Edge(isHorizontal: false, row: r, col: c);
        }
      }
    }

    return bestEdge;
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
                engineVersion: widget.engine.version,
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
  final int engineVersion;
  final PlayerConfig player1;
  final PlayerConfig player2;
  final Edge? hoveredEdge;
  final Edge? hintEdge;
  final bool isDark;

  _BoardPainter({
    required this.engine,
    required this.engineVersion,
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
    final geo = BoardGeometry.compute(size, engine.rows, engine.cols);
    final cellSize = geo.cellSize;
    final origin = geo.origin;
    final lineThickness = geo.lineThickness;
    final dotRadius = geo.dotRadius;

    // 1. Draw claimed box fills
    final recentBoxes = engine.history.isEmpty
        ? const <(int, int)>[]
        : engine.history.last.completedBoxes;
    for (int r = 0; r < engine.rows; r++) {
      for (int c = 0; c < engine.cols; c++) {
        final owner = engine.boxes[r][c];
        if (owner == 0) continue;
        final color = _colorForPlayer(owner);
        final isRecent = recentBoxes.contains((r, c));
        final rect = Rect.fromLTWH(
          origin.dx + c * cellSize + lineThickness * 0.3,
          origin.dy + r * cellSize + lineThickness * 0.3,
          cellSize - lineThickness * 0.6,
          cellSize - lineThickness * 0.6,
        );
        final rrect = RRect.fromRectAndRadius(rect, Radius.circular(cellSize * 0.12));
        canvas.drawRRect(
          rrect,
          Paint()
            ..color = color.withValues(
              alpha: isRecent ? (isDark ? 0.48 : 0.36) : (isDark ? 0.32 : 0.22),
            ),
        );
        if (isRecent) {
          canvas.drawRRect(
            rrect,
            Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = max(1.5, lineThickness * 0.35),
          );
        }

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
  bool shouldRepaint(covariant _BoardPainter oldDelegate) {
    return oldDelegate.engineVersion != engineVersion ||
        oldDelegate.hoveredEdge != hoveredEdge ||
        oldDelegate.hintEdge != hintEdge ||
        oldDelegate.isDark != isDark ||
        oldDelegate.player1.color != player1.color ||
        oldDelegate.player2.color != player2.color ||
        oldDelegate.player1.name != player1.name ||
        oldDelegate.player2.name != player2.name;
  }
}
