import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../engine/game_engine.dart';
import '../../models/board_layout.dart';
import '../../models/card.dart';
import '../../models/game_config.dart';
import '../../models/game_state.dart';
import '../theme.dart';
import 'chip_widget.dart';

/// Interactive 10×10 Sequent board with pinch-to-zoom, smart card outlines,
/// ringed chips that keep card labels readable, golden sequence frames, and a
/// 5-second animated running-light highlight around the last move's cell.
class BoardWidget extends StatefulWidget {
  const BoardWidget({
    super.key,
    required this.state,
    required this.assistOverlay,
    required this.activeTeam,
    required this.selectedCard,
    required this.onCellTap,
  });

  final GameState state;
  final AssistOverlay assistOverlay;
  final TeamId activeTeam;
  final PlayingCard? selectedCard;
  final ValueChanged<BoardPos> onCellTap;

  @override
  State<BoardWidget> createState() => _BoardWidgetState();
}

class _BoardWidgetState extends State<BoardWidget>
    with SingleTickerProviderStateMixin {
  static const Duration _runnerDuration = Duration(seconds: 5);

  late final AnimationController _runnerController;
  String? _lastMoveKey;

  String? _computeMoveKey(GameState state) {
    final move = state.lastMove;
    final pos = move?.position;
    if (move == null || pos == null) return null;
    return '${state.turnNumber}|${state.history.length}|${move.playerId}|${move.type.name}|${move.card?.code}|${pos.row},${pos.col}';
  }

  @override
  void initState() {
    super.initState();
    _runnerController = AnimationController(
      vsync: this,
      duration: _runnerDuration,
    );
    _lastMoveKey = _computeMoveKey(widget.state);
    if (_lastMoveKey != null) {
      _runnerController.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(covariant BoardWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextKey = _computeMoveKey(widget.state);
    if (nextKey != _lastMoveKey) {
      _lastMoveKey = nextKey;
      if (nextKey != null) {
        _runnerController.forward(from: 0);
      } else {
        _runnerController.reset();
      }
    }
  }

  @override
  void dispose() {
    _runnerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final lockedCells = state.lockedCells;
    final outlineColor = SequentTheme.teamColor(widget.activeTeam);
    final lastMovePos = state.lastMove?.position;
    final lastMoveTeam = state.lastMove?.team;

    const rowLabelWidth = 21.0;
    const colHeaderHeight = 16.0;
    const headerGap = 2.0;
    const framePad = 5.0;
    const frameBorder = 2.0;
    const cellGap = 2.0;

    return LayoutBuilder(
      builder: (context, outerConstraints) {
        final availW =
            outerConstraints.maxWidth - rowLabelWidth - headerGap - (framePad + frameBorder) * 2;
        final availH =
            outerConstraints.maxHeight - colHeaderHeight - headerGap - (framePad + frameBorder) * 2;
        final rawGridSize = availW < availH ? availW : availH;
        final gridSize = rawGridSize.isFinite && rawGridSize > 0 ? rawGridSize : 300.0;
        final cellSize = (gridSize - cellGap * (BoardLayout.size - 1)) / BoardLayout.size;

        return InteractiveViewer(
          minScale: 1.0,
          maxScale: 3.2,
          boundaryMargin: const EdgeInsets.all(24),
          child: Center(
            child: Container(
              padding: const EdgeInsets.all(framePad),
              decoration: BoxDecoration(
                color: const Color(0xFF0A1D16),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: SequentTheme.feltBorder,
                  width: frameBorder,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.45),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Top column labels: C1 .. C10
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(width: rowLabelWidth + headerGap, height: colHeaderHeight),
                      SizedBox(
                        width: gridSize,
                        height: colHeaderHeight,
                        child: Row(
                          children: List.generate(BoardLayout.size, (col) {
                            return Padding(
                              padding: EdgeInsets.only(
                                right: col == BoardLayout.size - 1 ? 0 : cellGap,
                              ),
                              child: SizedBox(
                                width: cellSize,
                                child: Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'C${col + 1}',
                                      style: const TextStyle(
                                        color: SequentTheme.goldLight,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.1,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: headerGap),
                  // Left row labels (R1 .. R10) + 10×10 grid stack
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: rowLabelWidth,
                        height: gridSize,
                        child: Column(
                          children: List.generate(BoardLayout.size, (row) {
                            return Padding(
                              padding: EdgeInsets.only(
                                bottom: row == BoardLayout.size - 1 ? 0 : cellGap,
                              ),
                              child: SizedBox(
                                height: cellSize,
                                child: Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'R${row + 1}',
                                      style: const TextStyle(
                                        color: SequentTheme.goldLight,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.1,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                      const SizedBox(width: headerGap),
                      SizedBox(
                        width: gridSize,
                        height: gridSize,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            GridView.builder(
                              physics: const NeverScrollableScrollPhysics(),
                              padding: EdgeInsets.zero,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: BoardLayout.size,
                                crossAxisSpacing: cellGap,
                                mainAxisSpacing: cellGap,
                              ),
                              itemCount: BoardLayout.totalCells,
                              itemBuilder: (context, index) {
                                final pos = BoardPos.fromIndex(index);
                                final card = BoardLayout.cardAt(pos);
                                final owner = state.ownerAt(pos);
                                final isCorner = BoardLayout.isCorner(pos.row, pos.col);
                                final isLocked = lockedCells.contains(pos);
                                final isLastMove = lastMovePos == pos;
                                final isHandMatch =
                                    widget.assistOverlay.handMatchingPositions.contains(pos);
                                final isSelectedTarget =
                                    widget.assistOverlay.selectedValidPositions.contains(pos);
                                final isRemoveTarget = isSelectedTarget &&
                                    widget.selectedCard?.isOneEyedJack == true;

                                return _BoardCell(
                                  card: card,
                                  owner: owner,
                                  isCorner: isCorner,
                                  isLocked: isLocked,
                                  isLastMove: isLastMove,
                                  isHandMatch: isHandMatch,
                                  isSelectedTarget: isSelectedTarget,
                                  isRemoveTarget: isRemoveTarget,
                                  outlineColor: outlineColor,
                                  onTap: () => widget.onCellTap(pos),
                                );
                              },
                            ),
                            // Golden capsule outline framing completed 5-in-a-row sequences
                            // without slashing across card labels inside chips.
                            IgnorePointer(
                              child: CustomPaint(
                                size: Size(gridSize, gridSize),
                                painter: _SequenceLinePainter(
                                  sequences: state.sequences,
                                ),
                              ),
                            ),
                            // 5-second running-light boundary highlight on the last move.
                            if (lastMovePos != null && lastMoveTeam != null)
                              IgnorePointer(
                                child: AnimatedBuilder(
                                  animation: _runnerController,
                                  builder: (context, _) {
                                    final active = _runnerController.value > 0 &&
                                        _runnerController.value < 1;
                                    if (!active) return const SizedBox.shrink();
                                    return CustomPaint(
                                      size: Size(gridSize, gridSize),
                                      painter: _LastMoveRunnerPainter(
                                        position: lastMovePos,
                                        teamColor: SequentTheme.teamColor(lastMoveTeam),
                                        progress: _runnerController.value,
                                      ),
                                    );
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BoardCell extends StatelessWidget {
  const _BoardCell({
    required this.card,
    required this.owner,
    required this.isCorner,
    required this.isLocked,
    required this.isLastMove,
    required this.isHandMatch,
    required this.isSelectedTarget,
    required this.isRemoveTarget,
    required this.outlineColor,
    required this.onTap,
  });

  final PlayingCard? card;
  final TeamId? owner;
  final bool isCorner;
  final bool isLocked;
  final bool isLastMove;
  final bool isHandMatch;
  final bool isSelectedTarget;
  final bool isRemoveTarget;
  final Color outlineColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bgColor = isCorner
        ? const Color(0xFF2B2111)
        : isSelectedTarget && !isRemoveTarget
            ? const Color(0xFFFFFBEB)
            : isHandMatch
                ? const Color(0xFFFFFDF4)
                : SequentTheme.ivory;

    final Border border;
    if (isRemoveTarget) {
      border = Border.all(color: SequentTheme.dangerRed, width: 2.2);
    } else if (isSelectedTarget) {
      border = Border.all(color: SequentTheme.gold, width: 2.3);
    } else if (isHandMatch) {
      // Assist #1: clear glowing outline for cards matching player's hand
      border = Border.all(color: outlineColor, width: 2.0);
    } else if (isCorner) {
      border = Border.all(color: SequentTheme.gold, width: 1.4);
    } else if (isLastMove) {
      border = Border.all(color: SequentTheme.goldLight, width: 1.8);
    } else {
      border = Border.all(color: Colors.black.withValues(alpha: 0.14), width: 0.6);
    }

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(5),
          border: border,
          boxShadow: isSelectedTarget
              ? [
                  BoxShadow(
                    color: (isRemoveTarget
                            ? SequentTheme.dangerRed
                            : SequentTheme.gold)
                        .withValues(alpha: 0.55),
                    blurRadius: 6,
                    spreadRadius: 0.5,
                  ),
                ]
              : isHandMatch
                  ? [
                      BoxShadow(
                        color: outlineColor.withValues(alpha: 0.45),
                        blurRadius: 4,
                      ),
                    ]
                  : null,
        ),
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            if (isCorner)
              const FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: EdgeInsets.all(2),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        color: SequentTheme.goldLight,
                        size: 14,
                      ),
                      Text(
                        'FREE',
                        style: TextStyle(
                          color: SequentTheme.goldLight,
                          fontSize: 7.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.4,
                          height: 1.0,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (card != null && owner == null)
              _CardLabel(card: card!),
            if (owner != null)
              Padding(
                padding: const EdgeInsets.all(1.5),
                child: ChipWidget(
                  team: owner!,
                  card: card,
                  isLocked: isLocked,
                  isLastMove: isLastMove,
                  isRemovableTarget: isRemoveTarget,
                ),
              ),
            if (isSelectedTarget && owner == null && !isCorner)
              Positioned(
                top: 2.5,
                right: 2.5,
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: SequentTheme.gold,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CardLabel extends StatelessWidget {
  const _CardLabel({required this.card});

  final PlayingCard card;

  @override
  Widget build(BuildContext context) {
    final color =
        card.suit.isRed ? SequentTheme.suitRed : SequentTheme.suitBlack;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1.5, vertical: 0.5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              card.rank.label,
              style: TextStyle(
                color: color,
                fontSize: 15.5,
                fontWeight: FontWeight.w900,
                height: 0.88,
                letterSpacing: -0.4,
              ),
            ),
            Text(
              card.suit.symbol,
              style: TextStyle(
                color: color,
                fontSize: 13.5,
                height: 0.88,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SequenceLinePainter extends CustomPainter {
  const _SequenceLinePainter({required this.sequences});

  final List<SequenceLine> sequences;

  @override
  void paint(Canvas canvas, Size size) {
    if (sequences.isEmpty) return;
    const gap = 2.0;
    final cell = (size.width - gap * (BoardLayout.size - 1)) / BoardLayout.size;

    for (final seq in sequences) {
      if (seq.cells.length < 2) continue;
      final start = seq.cells.first;
      final end = seq.cells.last;
      final p1 = Offset(
        start.col * (cell + gap) + cell / 2,
        start.row * (cell + gap) + cell / 2,
      );
      final p2 = Offset(
        end.col * (cell + gap) + cell / 2,
        end.row * (cell + gap) + cell / 2,
      );

      // Draw a glowing capsule border around the sequence without crossing card text.
      final vector = p2 - p1;
      final length = vector.distance;
      final angle = vector.direction;

      canvas.save();
      canvas.translate((p1.dx + p2.dx) / 2, (p1.dy + p2.dy) / 2);
      canvas.rotate(angle);
      final capsule = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset.zero,
          width: length + cell * 1.04,
          height: cell * 1.04,
        ),
        Radius.circular(cell * 0.24),
      );

      final halo = Paint()
        ..color = SequentTheme.gold.withValues(alpha: 0.45)
        ..strokeWidth = 5
        ..style = PaintingStyle.stroke;

      final border = Paint()
        ..color = SequentTheme.goldLight.withValues(alpha: 0.95)
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;

      canvas.drawRRect(capsule, halo);
      canvas.drawRRect(capsule, border);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _SequenceLinePainter oldDelegate) =>
      oldDelegate.sequences.length != sequences.length;
}

/// Draws a bright chasing "running light" around the perimeter of the last move
/// for 5 seconds so opponents immediately spot what changed on the board.
class _LastMoveRunnerPainter extends CustomPainter {
  const _LastMoveRunnerPainter({
    required this.position,
    required this.teamColor,
    required this.progress,
  });

  final BoardPos position;
  final Color teamColor;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 2.0;
    final cell = (size.width - gap * (BoardLayout.size - 1)) / BoardLayout.size;
    final rect = Rect.fromLTWH(
      position.col * (cell + gap) - 1.5,
      position.row * (cell + gap) - 1.5,
      cell + 3.0,
      cell + 3.0,
    );
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(6.5));
    final perimeterPath = ui.Path()..addRRect(rrect);

    // Gentle fade out in the last 15% of the 5-second run.
    final fade = progress > 0.85 ? (1.0 - progress) / 0.15 : 1.0;

    // Soft base glow around the entire boundary.
    final baseGlow = Paint()
      ..color = SequentTheme.gold.withValues(alpha: 0.35 * fade)
      ..strokeWidth = 4.5
      ..style = PaintingStyle.stroke;
    canvas.drawRRect(rrect, baseGlow);

    final baseStroke = Paint()
      ..color = teamColor.withValues(alpha: 0.75 * fade)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
    canvas.drawRRect(rrect, baseStroke);

    final metrics = perimeterPath.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final metric = metrics.first;
    final total = metric.length;

    // 4 smooth laps over 5 seconds.
    final headFrac = (progress * 4.0) % 1.0;
    final headDist = headFrac * total;
    const tailLenFrac = 0.32;
    const segments = 12;

    for (var i = 0; i < segments; i++) {
      final t0 = i / segments;
      final t1 = (i + 1) / segments;
      final segStart = headDist - total * tailLenFrac * (1.0 - t0);
      final segEnd = headDist - total * tailLenFrac * (1.0 - t1);
      final strength = t1 * t1;
      final paint = Paint()
        ..color = Color.lerp(
          teamColor,
          Colors.white,
          0.45 + 0.55 * t1,
        )!
            .withValues(alpha: (0.25 + 0.75 * strength) * fade)
        ..strokeWidth = 2.2 + 1.8 * t1
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      _drawWrappedSegment(canvas, metric, total, segStart, segEnd, paint);
    }

    // Bright leading spark dot.
    final tangent = metric.getTangentForOffset(headDist % total);
    if (tangent != null) {
      canvas.drawCircle(
        tangent.position,
        4.2,
        Paint()..color = SequentTheme.goldLight.withValues(alpha: 0.55 * fade),
      );
      canvas.drawCircle(
        tangent.position,
        2.4,
        Paint()..color = Colors.white.withValues(alpha: 0.98 * fade),
      );
    }
  }

  void _drawWrappedSegment(
    Canvas canvas,
    ui.PathMetric metric,
    double total,
    double rawStart,
    double rawEnd,
    Paint paint,
  ) {
    var start = rawStart % total;
    var end = rawEnd % total;
    if (start < 0) start += total;
    if (end < 0) end += total;
    if (start <= end) {
      canvas.drawPath(metric.extractPath(start, end), paint);
    } else {
      canvas.drawPath(metric.extractPath(start, total), paint);
      canvas.drawPath(metric.extractPath(0, end), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _LastMoveRunnerPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.position != position ||
      oldDelegate.teamColor != teamColor;
}
