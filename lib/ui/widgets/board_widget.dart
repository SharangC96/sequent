import 'package:material_ui/material_ui.dart';

import '../../engine/game_engine.dart';
import '../../models/board_layout.dart';
import '../../models/card.dart';
import '../../models/game_config.dart';
import '../../models/game_state.dart';
import '../theme.dart';
import 'chip_widget.dart';

/// Interactive 10×10 Sequent board with pinch-to-zoom, smart card outlines,
/// valid Jack targets, poker chips, and glowing completed-sequence lines.
class BoardWidget extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final lockedCells = state.lockedCells;
    final outlineColor = SequentTheme.teamColor(activeTeam);

    return InteractiveViewer(
      minScale: 1.0,
      maxScale: 3.2,
      boundaryMargin: const EdgeInsets.all(24),
      child: Center(
        child: AspectRatio(
          aspectRatio: 1,
          child: Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: const Color(0xFF0A1D16),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: SequentTheme.feltBorder,
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final boardSize = constraints.maxWidth;
                return Stack(
                  children: [
                    GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      padding: EdgeInsets.zero,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: BoardLayout.size,
                        crossAxisSpacing: 2,
                        mainAxisSpacing: 2,
                      ),
                      itemCount: BoardLayout.totalCells,
                      itemBuilder: (context, index) {
                        final pos = BoardPos.fromIndex(index);
                        final card = BoardLayout.cardAt(pos);
                        final owner = state.ownerAt(pos);
                        final isCorner = BoardLayout.isCorner(pos.row, pos.col);
                        final isLocked = lockedCells.contains(pos);
                        final isLastMove = state.lastMove?.position == pos;
                        final isHandMatch =
                            assistOverlay.handMatchingPositions.contains(pos);
                        final isSelectedTarget =
                            assistOverlay.selectedValidPositions.contains(pos);
                        final isRemoveTarget = isSelectedTarget &&
                            selectedCard?.isOneEyedJack == true;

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
                          onTap: () => onCellTap(pos),
                        );
                      },
                    ),
                    // Overlay sleek translucent connecting line for completed 5-in-a-row sequences
                    IgnorePointer(
                      child: CustomPaint(
                        size: Size(boardSize, boardSize),
                        painter: _SequenceLinePainter(
                          sequences: state.sequences,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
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
      border = Border.all(color: SequentTheme.dangerRed, width: 2.3);
    } else if (isSelectedTarget) {
      border = Border.all(color: SequentTheme.gold, width: 2.3);
    } else if (isHandMatch) {
      // Assist #1: clear glowing outline for cards matching player's hand
      border = Border.all(color: outlineColor, width: 2.0);
    } else if (isCorner) {
      border = Border.all(color: SequentTheme.gold, width: 1.4);
    } else if (isLastMove) {
      border = Border.all(color: SequentTheme.goldLight, width: 1.4);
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
            else if (card != null)
              _CardLabel(card: card!),
            if (owner != null)
              Padding(
                padding: const EdgeInsets.all(2.5),
                child: ChipWidget(
                  team: owner!,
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
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              card.rank.label,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                height: 0.95,
              ),
            ),
            Text(
              card.suit.symbol,
              style: TextStyle(
                color: color,
                fontSize: 11,
                height: 0.95,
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
    final cell = size.width / BoardLayout.size;

    for (final seq in sequences) {
      if (seq.cells.length < 2) continue;
      final start = seq.cells.first;
      final end = seq.cells.last;
      final p1 = Offset((start.col + 0.5) * cell, (start.row + 0.5) * cell);
      final p2 = Offset((end.col + 0.5) * cell, (end.row + 0.5) * cell);

      // Sleek outer gold border halo so chip stars remain crisp and readable.
      final glowPaint = Paint()
        ..color = SequentTheme.gold.withValues(alpha: 0.34)
        ..strokeWidth = cell * 0.72
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      final linePaint = Paint()
        ..color = SequentTheme.goldLight.withValues(alpha: 0.78)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      canvas.drawLine(p1, p2, glowPaint);
      canvas.drawLine(p1, p2, linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SequenceLinePainter oldDelegate) =>
      oldDelegate.sequences.length != sequences.length;
}
