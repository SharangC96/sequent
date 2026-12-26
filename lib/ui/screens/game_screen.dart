import 'package:material_ui/material_ui.dart';

import '../../models/board_layout.dart';
import '../../models/card.dart';
import '../../models/game_config.dart';
import '../../models/game_state.dart';
import '../../multiplayer/game_controller.dart';
import '../theme.dart';
import '../widgets/board_widget.dart';
import '../widgets/cleaned_pile_sheet.dart';
import '../widgets/game_stats_card.dart';
import '../widgets/move_ledger_widget.dart';
import '../widgets/playing_card_widget.dart';
import '../widgets/privacy_curtain.dart';
import '../widgets/rules_sheet.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.controller});

  final GameController controller;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  bool _victoryDismissed = false;
  String? _lastFinishedGameKey;

  void _syncVictoryState(GameState state) {
    if (!state.isGameOver) {
      _victoryDismissed = false;
      _lastFinishedGameKey = null;
      return;
    }
    final key =
        '${state.turnNumber}|${state.winner?.indexValue}|${state.isDraw}|${state.history.length}';
    if (_lastFinishedGameKey != key) {
      _lastFinishedGameKey = key;
      _victoryDismissed = false;
    }
  }

  void _showCleanedPile(GameState state) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => CleanedPileSheet(
        cleanedCards: state.autoCleanedPile,
        autoCleanEnabled: state.config.assist.autoCleanDrawPile,
      ),
    );
  }

  void _showAssistSheet(GameState state) {
    final c = widget.controller;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SequentTheme.felt,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => ListenableBuilder(
        listenable: c,
        builder: (_, _) {
          final assist = c.state?.config.assist ?? state.config.assist;
          final locked = c.isGameSettingsLocked;
          final isEditable =
              !locked && (c.mode == GameMode.passAndPlay || c.isHost);
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Game & Assist Controls',
                    style: TextStyle(
                      color: SequentTheme.ivory,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (locked)
                    Container(
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: SequentTheme.feltDark,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: SequentTheme.gold.withValues(alpha: 0.45),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.lock_outline_rounded,
                            color: SequentTheme.goldLight,
                            size: 16,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Game settings are locked while a match is in progress.',
                              style: TextStyle(
                                color: SequentTheme.ivoryDim,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (c.mode == GameMode.bluetoothClient)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text(
                        'Host controls shared game settings for Bluetooth games.',
                        style: TextStyle(color: SequentTheme.ivoryDim, fontSize: 12),
                      ),
                    ),
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Outline hand cards on board'),
                    value: assist.outlineHandCards,
                    activeThumbColor: SequentTheme.gold,
                    onChanged: isEditable
                        ? (v) => c.updateAssistDefaults(
                              assist.copyWith(outlineHandCards: v),
                            )
                        : null,
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Highlight dead cards in hand'),
                    value: assist.highlightDeadCards,
                    activeThumbColor: SequentTheme.gold,
                    onChanged: isEditable
                        ? (v) => c.updateAssistDefaults(
                              assist.copyWith(highlightDeadCards: v),
                            )
                        : null,
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Auto-clean dead cards from draw pile'),
                    value: assist.autoCleanDrawPile,
                    activeThumbColor: SequentTheme.gold,
                    onChanged: isEditable
                        ? (v) => c.updateAssistDefaults(
                              assist.copyWith(autoCleanDrawPile: v),
                            )
                        : null,
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Wild Jacks cannot complete a sequence'),
                    value: assist.disallowWildJackSequenceCompletion,
                    activeThumbColor: SequentTheme.gold,
                    onChanged: isEditable
                        ? (v) => c.updateAssistDefaults(
                              assist.copyWith(
                                disallowWildJackSequenceCompletion: v,
                              ),
                            )
                        : null,
                  ),
                  const Divider(color: SequentTheme.feltBorder),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Confirm before placing on board'),
                    subtitle: const Text('Personal preference on this device'),
                    value: c.confirmDirectPlacement,
                    activeThumbColor: SequentTheme.gold,
                    onChanged: (v) => c.setDirectTapPreference(confirmEachTime: v),
                  ),
                  const Divider(color: SequentTheme.feltBorder),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.menu_book_rounded, color: SequentTheme.gold),
                    title: const Text('How to Play'),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => const RulesSheet(),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _handleBoardTap(BoardPos pos) async {
    final c = widget.controller;
    final state = c.state;
    if (state == null || !c.canActNow) return;

    final handIndex = c.resolveDirectTapCardIndex(pos);
    if (handIndex == null) return;

    final hand = c.viewerHand;
    if (handIndex < 0 || handIndex >= hand.length) return;
    final playedCard = hand[handIndex];
    final boardCard = BoardLayout.cardAt(pos);
    final isRemove = playedCard.isOneEyedJack;
    final targetLabel = boardCard?.display ?? 'R${pos.row + 1}·C${pos.col + 1}';

    // Only prompt on valid playable actions so invalid taps immediately show feedback.
    final shouldPromptForChoice = !c.hasChosenDirectTapMode &&
        (isRemove
            ? state.ownerAt(pos) != null
            : state.ownerAt(pos) == null && !BoardLayout.isCorner(pos.row, pos.col));

    if (shouldPromptForChoice) {
      final confirmEveryTime = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: SequentTheme.felt,
          title: const Text(
            'Confirm board taps?',
            style: TextStyle(color: SequentTheme.ivory),
          ),
          content: Text(
            isRemove
                ? 'You tapped to remove the chip on $targetLabel. Want to confirm every move first, or place/remove immediately on tap?'
                : 'You tapped $targetLabel directly on the board. Want to confirm every move first, or place chips directly on tap?',
            style: const TextStyle(color: SequentTheme.ivoryDim),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Ask Every Time'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: SequentTheme.gold,
                foregroundColor: Colors.black,
              ),
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Place Directly'),
            ),
          ],
        ),
      );
      if (confirmEveryTime == null || !mounted) return;
      c.setDirectTapPreference(confirmEachTime: confirmEveryTime);
      c.playCardAt(handIndex, pos);
      return;
    }

    if (c.confirmDirectPlacement) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: SequentTheme.felt,
          title: Text(
            isRemove ? 'Remove chip on $targetLabel?' : 'Place chip on $targetLabel?',
            style: const TextStyle(color: SequentTheme.ivory),
          ),
          content: Text(
            isRemove
                ? 'Play ${playedCard.display} to remove the opponent chip on $targetLabel?'
                : 'Play ${playedCard.display} on $targetLabel?',
            style: const TextStyle(color: SequentTheme.ivoryDim),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor:
                    isRemove ? SequentTheme.dangerRed : SequentTheme.gold,
                foregroundColor: isRemove ? Colors.white : Colors.black,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(isRemove ? 'Remove' : 'Place'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }

    c.playCardAt(handIndex, pos);
  }

  Future<void> _confirmLeave() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: SequentTheme.felt,
        title: const Text('Leave game?', style: TextStyle(color: SequentTheme.ivory)),
        content: const Text(
          'Leaving will return you to the home screen.',
          style: TextStyle(color: SequentTheme.ivoryDim),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Stay'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: SequentTheme.dangerRed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await widget.controller.leaveSession();
      if (mounted) {
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final state = c.state;
        if (state == null) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Game ended or disconnected.'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () =>
                        Navigator.of(context).popUntil((r) => r.isFirst),
                    child: const Text('Back Home'),
                  ),
                ],
              ),
            ),
          );
        }

        final currentPlayer = state.currentPlayer;
        // Reset dismissal when a new game starts or a new game-over state arrives.
        final currentFinishKey = state.isGameOver
            ? '${state.turnNumber}|${state.winner?.indexValue}|${state.isDraw}|${state.history.length}'
            : null;
        if (_lastFinishedGameKey != currentFinishKey) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() => _syncVictoryState(state));
            }
          });
        }
        final hand = c.viewerHand;
        final overlay = c.currentAssistOverlay;
        final selectedIdx = c.selectedHandIndex;
        final selectedCard =
            (selectedIdx != null && selectedIdx < hand.length)
                ? hand[selectedIdx]
                : null;
        final selectedIsDead =
            selectedIdx != null && overlay.deadCardIndices.contains(selectedIdx);
        final teams = TeamId.values.take(state.config.teamCount).toList();
        final teamColor = SequentTheme.teamColor(currentPlayer.team);

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _confirmLeave();
          },
          child: Scaffold(
            backgroundColor: SequentTheme.feltDark,
            body: SafeArea(
              child: Stack(
                children: [
                  Column(
                    children: [
                      // Compact top HUD bar
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 6, 4),
                        child: Row(
                          children: [
                            // Turn pill
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: teamColor.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: teamColor, width: 1.5),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 10,
                                      height: 10,
                                      decoration: BoxDecoration(
                                        color: teamColor,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 7),
                                    Flexible(
                                      child: Text(
                                        c.canActNow
                                            ? "${currentPlayer.name}'s turn"
                                            : 'Waiting: ${currentPlayer.name}',
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: SequentTheme.ivory,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Draw pile counter
                            _statPill(
                              icon: Icons.layers_rounded,
                              label: '${state.drawPileCount}',
                              tooltip: 'Cards left in draw pile',
                            ),
                            const SizedBox(width: 6),
                            // Assist #3: Cleaned dead cards badge
                            InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => _showCleanedPile(state),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: SequentTheme.gold.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: SequentTheme.gold.withValues(alpha: 0.7),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.cleaning_services_rounded,
                                      color: SequentTheme.goldLight,
                                      size: 14,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${state.autoCleanedPile.length}',
                                      style: const TextStyle(
                                        color: SequentTheme.goldLight,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Assist controls',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.auto_fix_high_rounded,
                                color: SequentTheme.ivory,
                                size: 20,
                              ),
                              onPressed: () => _showAssistSheet(state),
                            ),
                            IconButton(
                              tooltip: 'Leave',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.exit_to_app_rounded,
                                color: SequentTheme.ivoryDim,
                                size: 20,
                              ),
                              onPressed: _confirmLeave,
                            ),
                          ],
                        ),
                      ),

                      // Team sequence scoreboard strip (uses player names)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 14,
                          runSpacing: 4,
                          children: teams.map((team) {
                            final seqs = state.sequencesForTeam(team);
                            final target = state.config.sequencesToWin;
                            final color = SequentTheme.teamColor(team);
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '${team.label} $seqs/$target',
                                  style: TextStyle(
                                    color: SequentTheme.teamLightColor(team),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      ),

                      // Main 10×10 interactive board
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: BoardWidget(
                            state: state,
                            assistOverlay: overlay,
                            activeTeam: c.viewerTeam ?? currentPlayer.team,
                            selectedCard: selectedCard,
                            onCellTap: _handleBoardTap,
                          ),
                        ),
                      ),

                      // Compact recent moves ledger (tap to expand full history)
                      MoveLedgerWidget(state: state),

                      // Contextual assist / error / action strip
                      _buildActionStrip(
                        controller: c,
                        state: state,
                        selectedIsDead: selectedIsDead,
                        selectedCardLabel: selectedCard?.display,
                        selectedIsOneEyed: selectedCard?.isOneEyedJack == true,
                        selectedIsTwoEyed: selectedCard?.isTwoEyedJack == true,
                        deadCount: overlay.deadCardIndices.length,
                      ),

                      // Compact post-game bar when victory dialog is dismissed
                      if (state.isGameOver && _victoryDismissed)
                        _PostGameBar(
                          state: state,
                          canRestart: c.mode == GameMode.passAndPlay || c.isHost,
                          onShowResults: () =>
                              setState(() => _victoryDismissed = false),
                          onPlayAgain: c.startGame,
                          onHome: () async {
                            await c.leaveSession();
                            if (context.mounted) {
                              Navigator.of(context).popUntil((r) => r.isFirst);
                            }
                          },
                        ),

                      // Player's hand tray (hidden once game ends & dismissed to keep board large)
                      if (!(state.isGameOver && _victoryDismissed))
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(10, 18, 10, 12),
                          decoration: const BoxDecoration(
                            color: SequentTheme.felt,
                            border: Border(
                              top: BorderSide(color: SequentTheme.feltBorder, width: 1.5),
                            ),
                          ),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            clipBehavior: Clip.none,
                            child: Row(
                              children: List.generate(hand.length, (i) {
                                final card = hand[i];
                                return Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  child: PlayingCardWidget(
                                    card: card,
                                    isSelected: selectedIdx == i,
                                    isDead: overlay.deadCardIndices.contains(i),
                                    enabled: c.canActNow,
                                    onTap: () => c.selectHandCard(i),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ),
                    ],
                  ),

                  // Pass & Play privacy curtain
                  if (c.privacyCurtainVisible && !state.isGameOver)
                    PrivacyCurtain(
                      player: currentPlayer,
                      onReveal: c.revealPassAndPlayHand,
                    ),

                  // Victory / Draw overlay (dismissible so players can inspect final board)
                  if (state.isGameOver && !_victoryDismissed)
                    _VictoryOverlay(
                      state: state,
                      canRestart: c.mode == GameMode.passAndPlay || c.isHost,
                      onDismiss: () => setState(() => _victoryDismissed = true),
                      onPlayAgain: c.startGame,
                      onHome: () async {
                        await c.leaveSession();
                        if (context.mounted) {
                          Navigator.of(context).popUntil((r) => r.isFirst);
                        }
                      },
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _statPill({
    required IconData icon,
    required String label,
    required String tooltip,
  }) {
    return Tooltip(
      message: tooltip,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: SequentTheme.feltSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: SequentTheme.feltBorder),
        ),
        child: Row(
          children: [
            Icon(icon, color: SequentTheme.ivoryDim, size: 14),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: SequentTheme.ivory,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionStrip({
    required GameController controller,
    required GameState state,
    required bool selectedIsDead,
    required String? selectedCardLabel,
    required bool selectedIsOneEyed,
    required bool selectedIsTwoEyed,
    required int deadCount,
  }) {
    if (state.isGameOver && _victoryDismissed) {
      return const SizedBox.shrink();
    }
    if (controller.lastError != null) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: SequentTheme.dangerRed.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: SequentTheme.dangerRed),
        ),
        child: Text(
          controller.lastError!,
          textAlign: TextAlign.center,
          style: const TextStyle(color: SequentTheme.ivory, fontSize: 12.5),
        ),
      );
    }

    if (selectedIsDead && controller.canActNow) {
      final canDiscard = !state.deadDiscardUsedThisTurn ||
          state.config.assist.allowUnlimitedDeadDiscards;
      return Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: SequentTheme.deadAmber.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: SequentTheme.deadAmber),
        ),
        child: Row(
          children: [
            const Icon(Icons.warning_amber_rounded,
                color: SequentTheme.goldLight, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                canDiscard
                    ? '$selectedCardLabel is dead (both spaces occupied).'
                    : 'Already replaced a dead card this turn.',
                style: const TextStyle(
                  color: SequentTheme.ivory,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (canDiscard)
              FilledButton(
                onPressed: controller.discardSelectedDeadCard,
                style: FilledButton.styleFrom(
                  backgroundColor: SequentTheme.gold,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  minimumSize: Size.zero,
                ),
                child: const Text('Discard & Draw', style: TextStyle(fontSize: 12)),
              ),
          ],
        ),
      );
    }

    if (controller.canCurrentViewerPassStuck) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
        child: FilledButton.icon(
          onPressed: controller.passTurnIfStuck,
          icon: const Icon(Icons.skip_next_rounded, size: 18),
          label: const Text('No playable moves — Pass turn'),
        ),
      );
    }

    final hint = !controller.canActNow
        ? 'Waiting for ${state.currentPlayer.name} to play...'
        : selectedCardLabel == null
            ? (deadCount > 0
                ? 'Select a card • $deadCount dead card${deadCount == 1 ? '' : 's'} highlighted'
                : 'Tap a glowing space on the board (or a card below)')
            : selectedIsOneEyed
                ? 'One-Eyed Jack: tap a red-ringed opponent chip to remove'
                : selectedIsTwoEyed
                    ? (state.config.assist.disallowWildJackSequenceCompletion
                        ? 'Two-Eyed Jack: open space (cannot finish a sequence)'
                        : 'Two-Eyed Jack: tap any highlighted open space')
                    : 'Tap a glowing $selectedCardLabel space on the board';

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      child: Text(
        hint,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: SequentTheme.ivoryDim,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _VictoryOverlay extends StatelessWidget {
  const _VictoryOverlay({
    required this.state,
    required this.canRestart,
    required this.onDismiss,
    required this.onPlayAgain,
    required this.onHome,
  });

  final GameState state;
  final bool canRestart;
  final VoidCallback onDismiss;
  final VoidCallback onPlayAgain;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final winner = state.winner;
    final accent =
        winner != null ? SequentTheme.teamColor(winner) : SequentTheme.gold;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onDismiss,
      child: Container(
        color: Colors.black.withValues(alpha: 0.62),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(24),
        child: GestureDetector(
          // Absorb taps inside the card so only backdrop taps dismiss.
          onTap: () {},
          child: Container(
            constraints: BoxConstraints(
              maxWidth: 380,
              maxHeight: MediaQuery.of(context).size.height * 0.85,
            ),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            decoration: BoxDecoration(
              color: SequentTheme.felt,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: accent, width: 2.5),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.35),
                  blurRadius: 24,
                ),
              ],
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Align(
                    alignment: Alignment.topRight,
                    child: IconButton(
                      tooltip: 'Dismiss to view board',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.close_rounded,
                        color: SequentTheme.ivoryDim,
                      ),
                      onPressed: onDismiss,
                    ),
                  ),
                  Icon(Icons.emoji_events_rounded, color: SequentTheme.gold, size: 46),
                  const SizedBox(height: 6),
                  Text(
                    winner != null ? 'Team ${winner.label} Wins!' : 'Draw Game!',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: SequentTheme.ivory,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Turns played: ${state.turnNumber} • Dead cards cleaned: ${state.autoCleanedPile.length}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: SequentTheme.ivoryDim, fontSize: 12.5),
                  ),
                  const SizedBox(height: 14),
                  GameStatsCard(state: state),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: onDismiss,
                      icon: const Icon(Icons.visibility_rounded, size: 18),
                      label: const Text('View Final Board'),
                    ),
                  ),
                  if (canRestart) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: onPlayAgain,
                        style: FilledButton.styleFrom(backgroundColor: accent),
                        icon: const Icon(Icons.replay_rounded),
                        label: const Text('Play Again'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: onHome,
                      child: const Text(
                        'Back to Home',
                        style: TextStyle(color: SequentTheme.ivoryDim),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PostGameBar extends StatelessWidget {
  const _PostGameBar({
    required this.state,
    required this.canRestart,
    required this.onShowResults,
    required this.onPlayAgain,
    required this.onHome,
  });

  final GameState state;
  final bool canRestart;
  final VoidCallback onShowResults;
  final VoidCallback onPlayAgain;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final winner = state.winner;
    final accent =
        winner != null ? SequentTheme.teamColor(winner) : SequentTheme.gold;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: SequentTheme.felt,
        border: Border(
          top: BorderSide(color: accent, width: 2),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.emoji_events_rounded, color: SequentTheme.gold, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  winner != null ? 'Team ${winner.label} Wins!' : 'Draw Game!',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SequentTheme.ivory,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                Text(
                  '${state.turnNumber} turns • Tap Results to reopen',
                  style: const TextStyle(
                    color: SequentTheme.ivoryDim,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onShowResults,
            child: const Text(
              'Results',
              style: TextStyle(color: SequentTheme.goldLight),
            ),
          ),
          if (canRestart)
            FilledButton(
              onPressed: onPlayAgain,
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                minimumSize: Size.zero,
              ),
              child: const Text('Play Again', style: TextStyle(fontSize: 12)),
            ),
          IconButton(
            tooltip: 'Back to Home',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.home_rounded, color: SequentTheme.ivoryDim),
            onPressed: onHome,
          ),
        ],
      ),
    );
  }
}
