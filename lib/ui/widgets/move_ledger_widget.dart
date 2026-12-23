import 'package:material_ui/material_ui.dart';

import '../../models/board_layout.dart';
import '../../models/game_config.dart';
import '../../models/game_state.dart';
import '../theme.dart';

/// Compact on-screen ledger showing the latest player moves, plus a tap-to-open
/// full move history modal sheet.
class MoveLedgerWidget extends StatelessWidget {
  const MoveLedgerWidget({
    super.key,
    required this.state,
    this.maxVisible = 3,
  });

  final GameState state;
  final int maxVisible;

  String _playerName(String playerId) {
    return state.config.players
        .firstWhere(
          (p) => p.id == playerId,
          orElse: () => PlayerProfile(
            id: playerId,
            name: 'Player',
            team: TeamId.emerald,
          ),
        )
        .name;
  }

  void _openFullSheet(BuildContext context) {
    final reversed = state.history.reversed.toList();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.65,
        ),
        decoration: const BoxDecoration(
          color: SequentTheme.felt,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: SequentTheme.feltBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(Icons.history_rounded, color: SequentTheme.gold),
                const SizedBox(width: 8),
                Text(
                  'Move Ledger (${reversed.length})',
                  style: const TextStyle(
                    color: SequentTheme.ivory,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (reversed.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'No moves recorded yet.',
                    style: TextStyle(color: SequentTheme.ivoryDim),
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: reversed.length,
                  separatorBuilder: (_, _) => const Divider(
                    height: 1,
                    color: SequentTheme.feltBorder,
                  ),
                  itemBuilder: (_, i) {
                    final move = reversed[i];
                    return _LedgerRow(
                      move: move,
                      playerName: _playerName(move.playerId),
                      isLatest: i == 0,
                      moveNumber: reversed.length - i,
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reversed = state.history.reversed.take(maxVisible).toList();

    return Container(
      margin: const EdgeInsets.fromLTRB(10, 4, 10, 4),
      decoration: BoxDecoration(
        color: SequentTheme.felt.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SequentTheme.feltBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openFullSheet(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.history_rounded,
                    color: SequentTheme.goldLight,
                    size: 13.5,
                  ),
                  const SizedBox(width: 5),
                  const Text(
                    'RECENT MOVES',
                    style: TextStyle(
                      color: SequentTheme.goldLight,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const Spacer(),
                  if (state.history.isNotEmpty)
                    Text(
                      'All (${state.history.length}) ›',
                      style: const TextStyle(
                        color: SequentTheme.ivoryDim,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              if (reversed.isEmpty)
                const Text(
                  'No moves yet — tap a card in your hand to start.',
                  style: TextStyle(
                    color: SequentTheme.ivoryDim,
                    fontSize: 11.5,
                  ),
                )
              else
                ...List.generate(reversed.length, (i) {
                  final move = reversed[i];
                  return Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : 2.5),
                    child: _CompactLedgerLine(
                      move: move,
                      playerName: _playerName(move.playerId),
                      isLatest: i == 0,
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactLedgerLine extends StatelessWidget {
  const _CompactLedgerLine({
    required this.move,
    required this.playerName,
    required this.isLatest,
  });

  final MoveRecord move;
  final String playerName;
  final bool isLatest;

  @override
  Widget build(BuildContext context) {
    final teamColor = SequentTheme.teamColor(move.team);
    final posLabel = move.position != null
        ? 'R${move.position!.row + 1}·C${move.position!.col + 1}'
        : null;
    final boardTargetCard =
        (move.position != null && move.card?.isJack == true)
            ? BoardLayout.cardAt(move.position!)
            : null;
    final actionText = switch (move.type) {
      MoveType.place =>
        move.card?.isTwoEyedJack == true ? 'Wild' : 'Placed',
      MoveType.remove => 'Removed',
      MoveType.discardDead => 'Dead ↻',
      MoveType.passNoMoves => 'Passed',
    };
    final cardColor = move.card == null
        ? SequentTheme.ivory
        : (move.card!.suit.isRed ? const Color(0xFFFCA5A5) : SequentTheme.ivory);
    final targetCardColor = boardTargetCard == null
        ? SequentTheme.ivory
        : (boardTargetCard.suit.isRed
            ? const Color(0xFFFCA5A5)
            : SequentTheme.ivory);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
      decoration: BoxDecoration(
        color: isLatest
            ? SequentTheme.gold.withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        border: isLatest
            ? Border.all(color: SequentTheme.gold.withValues(alpha: 0.55), width: 0.9)
            : null,
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: teamColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    playerName,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isLatest ? SequentTheme.ivory : SequentTheme.ivoryDim,
                      fontWeight: isLatest ? FontWeight.w800 : FontWeight.w600,
                      fontSize: 11.5,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  actionText,
                  style: const TextStyle(
                    color: SequentTheme.ivoryDim,
                    fontSize: 11,
                  ),
                ),
                if (move.card != null) ...[
                  const SizedBox(width: 4),
                  Text(
                    move.card!.display,
                    style: TextStyle(
                      color: cardColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 11.5,
                    ),
                  ),
                ],
                if (boardTargetCard != null) ...[
                  const SizedBox(width: 3),
                  Text(
                    '→ ${boardTargetCard.display}',
                    style: TextStyle(
                      color: targetCardColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                ],
                if (move.newSequences > 0) ...[
                  const SizedBox(width: 5),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: SequentTheme.gold,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '+${move.newSequences} SEQ',
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 8.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (posLabel != null) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              decoration: BoxDecoration(
                color: SequentTheme.feltDark.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                  color: isLatest
                      ? SequentTheme.gold.withValues(alpha: 0.6)
                      : SequentTheme.feltBorder,
                  width: 0.8,
                ),
              ),
              child: Text(
                posLabel,
                style: TextStyle(
                  color: isLatest ? SequentTheme.goldLight : SequentTheme.ivoryDim,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LedgerRow extends StatelessWidget {
  const _LedgerRow({
    required this.move,
    required this.playerName,
    required this.isLatest,
    required this.moveNumber,
  });

  final MoveRecord move;
  final String playerName;
  final bool isLatest;
  final int moveNumber;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '#$moveNumber',
              style: TextStyle(
                color: isLatest ? SequentTheme.goldLight : SequentTheme.ivoryDim,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: _CompactLedgerLine(
              move: move,
              playerName: playerName,
              isLatest: isLatest,
            ),
          ),
        ],
      ),
    );
  }
}
