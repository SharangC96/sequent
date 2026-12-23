import 'dart:math';

import '../models/board_layout.dart';
import '../models/card.dart';
import '../models/game_config.dart';
import '../models/game_state.dart';

/// Returned when a move cannot be legally applied.
class MoveResult {
  const MoveResult.ok(this.state)
      : error = null;

  const MoveResult.err(this.state, this.error);

  final GameState state;
  final String? error;

  bool get isOk => error == null;
}

/// Summary of smart-assist hints computed for a player's hand on the board.
class AssistOverlay {
  const AssistOverlay({
    required this.handMatchingPositions,
    required this.selectedValidPositions,
    required this.deadCardIndices,
  });

  /// Assist #1: Open board spaces matching any normal card currently in hand.
  final Set<BoardPos> handMatchingPositions;

  /// Exact valid target spaces for the currently selected card in hand.
  /// (Open matching spaces for normal cards, all open non-corner spaces for 2-eyed Jack,
  /// removable opponent chips for 1-eyed Jack.)
  final Set<BoardPos> selectedValidPositions;

  /// Assist #2: Hand indices corresponding to dead cards (both board spaces occupied).
  final Set<int> deadCardIndices;
}

/// Pure, deterministic Sequence rules engine + all 3 smart assist features.
class GameEngine {
  GameEngine({Random? random}) : _random = random ?? Random();

  final Random _random;

  static const List<List<int>> _directions = [
    [0, 1], // Horizontal
    [1, 0], // Vertical
    [1, 1], // Diagonal down-right
    [1, -1], // Diagonal down-left
  ];

  /// Creates and deals a brand-new game.
  GameState newGame(GameConfig config) {
    final deck = PlayingCard.buildDoubleDeck()..shuffle(_random);
    final handSize = GameConfig.handSizeForPlayerCount(config.players.length);

    final hands = <String, List<PlayingCard>>{};
    final handCounts = <String, int>{};
    for (final player in config.players) {
      final cards = <PlayingCard>[];
      for (var i = 0; i < handSize && deck.isNotEmpty; i++) {
        cards.add(deck.removeLast());
      }
      hands[player.id] = cards;
      handCounts[player.id] = cards.length;
    }

    final initial = GameState(
      config: config,
      board: List<TeamId?>.filled(BoardLayout.totalCells, null),
      hands: hands,
      handCounts: handCounts,
      drawPile: deck,
      discardPile: const [],
      autoCleanedPile: const [],
      sequences: const [],
      currentPlayerIndex: 0,
      turnNumber: 1,
      deadDiscardUsedThisTurn: false,
      drawPileCount: deck.length,
    );

    return cleanDrawPile(initial).state;
  }

  // ---------------------------------------------------------------------------
  // Smart Assist #1 & #2 helpers
  // ---------------------------------------------------------------------------

  /// Returns true if a normal (non-Jack) card has both matching board spaces occupied.
  bool isCardDead(GameState state, PlayingCard card) {
    if (card.isJack) return false;
    final positions = BoardLayout.positionsFor(card);
    if (positions.isEmpty) return true;
    return positions.every((pos) => state.ownerAt(pos) != null);
  }

  /// Computes all valid board target positions for playing [card] as [team].
  Set<BoardPos> validTargetsForCard(
    GameState state,
    PlayingCard card,
    TeamId team,
  ) {
    final targets = <BoardPos>{};
    if (state.isGameOver) return targets;

    if (card.isTwoEyedJack) {
      final blockSequenceWin =
          state.config.assist.disallowWildJackSequenceCompletion;
      for (var r = 0; r < BoardLayout.size; r++) {
        for (var c = 0; c < BoardLayout.size; c++) {
          if (BoardLayout.isCorner(r, c)) continue;
          final pos = BoardPos(r, c);
          if (state.ownerAt(pos) != null) continue;
          if (blockSequenceWin &&
              _wouldCompleteSequenceWithPlacement(state, pos, team)) {
            continue;
          }
          targets.add(pos);
        }
      }
      return targets;
    }

    if (card.isOneEyedJack) {
      final locked = state.lockedCells;
      for (var r = 0; r < BoardLayout.size; r++) {
        for (var c = 0; c < BoardLayout.size; c++) {
          if (BoardLayout.isCorner(r, c)) continue;
          final pos = BoardPos(r, c);
          final owner = state.ownerAt(pos);
          if (owner != null && owner != team && !locked.contains(pos)) {
            targets.add(pos);
          }
        }
      }
      return targets;
    }

    for (final pos in BoardLayout.positionsFor(card)) {
      if (state.ownerAt(pos) == null) {
        targets.add(pos);
      }
    }
    return targets;
  }

  /// Computes the smart-assist board overlay and dead-card highlights for [playerId].
  AssistOverlay computeAssistOverlay(
    GameState state,
    String playerId, {
    int? selectedHandIndex,
  }) {
    final hand = state.hands[playerId] ?? const [];
    final player = state.config.players.firstWhere(
      (p) => p.id == playerId,
      orElse: () => state.currentPlayer,
    );

    final matching = <BoardPos>{};
    final deadIndices = <int>{};

    for (var i = 0; i < hand.length; i++) {
      final card = hand[i];
      if (card.isJack) continue;
      if (isCardDead(state, card)) {
        deadIndices.add(i);
      } else {
        for (final pos in BoardLayout.positionsFor(card)) {
          if (state.ownerAt(pos) == null) {
            matching.add(pos);
          }
        }
      }
    }

    var selectedValid = <BoardPos>{};
    if (selectedHandIndex != null &&
        selectedHandIndex >= 0 &&
        selectedHandIndex < hand.length) {
      selectedValid = validTargetsForCard(state, hand[selectedHandIndex], player.team);
    }

    return AssistOverlay(
      handMatchingPositions: matching,
      selectedValidPositions: selectedValid,
      deadCardIndices: deadIndices,
    );
  }

  // ---------------------------------------------------------------------------
  // Smart Assist #3: Clean Draw Pile
  // ---------------------------------------------------------------------------

  /// Removes every dead card from [GameState.drawPile] and places it in
  /// [GameState.autoCleanedPile], keeping the draw pile clean.
  ({GameState state, int cleanedCount}) cleanDrawPile(GameState state) {
    if (!state.config.assist.autoCleanDrawPile || state.drawPile.isEmpty) {
      return (state: state, cleanedCount: 0);
    }

    final live = <PlayingCard>[];
    final newlyCleaned = <PlayingCard>[];

    for (final card in state.drawPile) {
      if (isCardDead(state, card)) {
        newlyCleaned.add(card);
      } else {
        live.add(card);
      }
    }

    if (newlyCleaned.isEmpty) {
      return (state: state, cleanedCount: 0);
    }

    return (
      state: state.copyWith(
        drawPile: live,
        drawPileCount: live.length,
        autoCleanedPile: [...state.autoCleanedPile, ...newlyCleaned],
      ),
      cleanedCount: newlyCleaned.length,
    );
  }

  /// When a One-Eyed Jack frees up a space for a card that was previously
  /// auto-pruned, optionally restore matching cards back into the draw pile.
  GameState _restoreCleanedForCard(GameState state, PlayingCard card) {
    if (!state.config.assist.restoreCleanedOnJackRemove ||
        state.autoCleanedPile.isEmpty) {
      return state;
    }

    final remainingCleaned = <PlayingCard>[];
    final restored = <PlayingCard>[];
    for (final c in state.autoCleanedPile) {
      if (c == card) {
        restored.add(c);
      } else {
        remainingCleaned.add(c);
      }
    }

    if (restored.isEmpty) return state;

    final updatedPile = [...state.drawPile, ...restored]..shuffle(_random);
    return state.copyWith(
      drawPile: updatedPile,
      drawPileCount: updatedPile.length,
      autoCleanedPile: remainingCleaned,
    );
  }

  /// Draws a single replacement card, reshuffling live discards if needed
  /// and guaranteeing clean draw pile pruning when enabled.
  ({GameState state, PlayingCard? card, int cleanedCount}) _drawReplacement(
    GameState state,
  ) {
    var totalCleaned = 0;

    var cleaned = cleanDrawPile(state);
    state = cleaned.state;
    totalCleaned += cleaned.cleanedCount;

    if (state.drawPile.isEmpty && state.discardPile.isNotEmpty) {
      final liveReshuffle = <PlayingCard>[];
      final deadReshuffle = <PlayingCard>[];
      for (final card in state.discardPile) {
        if (state.config.assist.autoCleanDrawPile && isCardDead(state, card)) {
          deadReshuffle.add(card);
        } else {
          liveReshuffle.add(card);
        }
      }
      liveReshuffle.shuffle(_random);
      totalCleaned += deadReshuffle.length;
      state = state.copyWith(
        drawPile: liveReshuffle,
        drawPileCount: liveReshuffle.length,
        discardPile: const [],
        autoCleanedPile: [...state.autoCleanedPile, ...deadReshuffle],
      );
    }

    if (state.drawPile.isEmpty) {
      return (state: state, card: null, cleanedCount: totalCleaned);
    }

    final drawPile = List<PlayingCard>.from(state.drawPile);
    final drawn = drawPile.removeLast();
    state = state.copyWith(
      drawPile: drawPile,
      drawPileCount: drawPile.length,
    );
    return (state: state, card: drawn, cleanedCount: totalCleaned);
  }

  // ---------------------------------------------------------------------------
  // Gameplay actions
  // ---------------------------------------------------------------------------

  /// Plays a card from the active player's hand at [targetPos].
  MoveResult playCard(
    GameState state, {
    required String playerId,
    required int handIndex,
    required BoardPos targetPos,
    int? turnElapsedMs,
  }) {
    if (state.isGameOver) {
      return MoveResult.err(state, 'Game is already over.');
    }
    final current = state.currentPlayer;
    if (current.id != playerId) {
      return MoveResult.err(state, 'Not your turn.');
    }
    final hand = List<PlayingCard>.from(state.hands[playerId] ?? const []);
    if (handIndex < 0 || handIndex >= hand.length) {
      return MoveResult.err(state, 'Invalid card selection.');
    }

    final card = hand[handIndex];
    final validTargets = validTargetsForCard(state, card, current.team);
    if (!validTargets.contains(targetPos)) {
      if (card.isTwoEyedJack &&
          state.config.assist.disallowWildJackSequenceCompletion &&
          !BoardLayout.isCorner(targetPos.row, targetPos.col) &&
          state.ownerAt(targetPos) == null &&
          _wouldCompleteSequenceWithPlacement(state, targetPos, current.team)) {
        return MoveResult.err(
          state,
          'House rule: a wild Jack cannot complete a sequence.',
        );
      }
      return MoveResult.err(state, 'That board space is not valid for ${card.display}.');
    }

    final board = List<TeamId?>.from(state.board);
    final isRemove = card.isOneEyedJack;
    if (isRemove) {
      board[targetPos.index] = null;
    } else {
      board[targetPos.index] = current.team;
    }

    // Remove played card from hand & push to discard pile.
    hand.removeAt(handIndex);
    var nextState = state.copyWith(
      board: board,
      discardPile: [...state.discardPile, card],
      hands: {...state.hands, playerId: hand},
      handCounts: {...state.handCounts, playerId: hand.length},
    );

    // If a chip was removed with a 1-eyed Jack, restore previously pruned copies of that card.
    if (isRemove) {
      final freedCard = BoardLayout.cardAt(targetPos);
      if (freedCard != null) {
        nextState = _restoreCleanedForCard(nextState, freedCard);
      }
    }

    // Detect any newly completed 5-in-a-row sequences for the acting team.
    var newSeqCount = 0;
    if (!isRemove) {
      final updatedSequences = _detectAndLockSequences(
        nextState.board,
        nextState.sequences,
        current.team,
      );
      newSeqCount = updatedSequences.length - nextState.sequences.length;
      nextState = nextState.copyWith(sequences: updatedSequences);
    }

    // Check victory before drawing.
    TeamId? winner;
    if (nextState.sequencesForTeam(current.team) >= configWinTarget(nextState)) {
      winner = current.team;
    }

    // Proactively clean dead cards created by this placement (Assist #3).
    var cleanedCount = 0;
    if (winner == null) {
      final drawRes = _drawReplacement(nextState);
      nextState = drawRes.state;
      cleanedCount = drawRes.cleanedCount;
      if (drawRes.card != null) {
        final updatedHand = List<PlayingCard>.from(nextState.hands[playerId] ?? const [])
          ..add(drawRes.card!);
        nextState = nextState.copyWith(
          hands: {...nextState.hands, playerId: updatedHand},
          handCounts: {...nextState.handCounts, playerId: updatedHand.length},
        );
      }
    }

    final move = MoveRecord(
      type: isRemove ? MoveType.remove : MoveType.place,
      playerId: playerId,
      team: current.team,
      card: card,
      position: targetPos,
      cleanedCount: cleanedCount,
      newSequences: newSeqCount,
    );

    final nextPlayerIdx = winner != null
        ? nextState.currentPlayerIndex
        : (nextState.currentPlayerIndex + 1) % nextState.config.players.length;

    final updatedStats = (turnElapsedMs == null && !card.isJack)
        ? nextState.playerStats
        : _recordTurnTime(
            nextState.playerStats,
            playerId,
            turnElapsedMs,
            playedJack: card.isJack,
          );

    nextState = nextState.copyWith(
      currentPlayerIndex: nextPlayerIdx,
      turnNumber: winner != null ? nextState.turnNumber : nextState.turnNumber + 1,
      deadDiscardUsedThisTurn: false,
      winner: winner,
      lastMove: move,
      history: [...nextState.history, move],
      playerStats: updatedStats,
    );

    // Check stalemate (no player has a playable move and draw pile is empty).
    if (winner == null && _isStalemate(nextState)) {
      nextState = nextState.copyWith(isDraw: true);
    }

    return MoveResult.ok(nextState);
  }

  /// Discards a dead card from the active player's hand and draws a replacement.
  /// Keeps the current player's turn so they can make their real move.
  MoveResult discardDeadCard(
    GameState state, {
    required String playerId,
    required int handIndex,
  }) {
    if (state.isGameOver) {
      return MoveResult.err(state, 'Game is already over.');
    }
    final current = state.currentPlayer;
    if (current.id != playerId) {
      return MoveResult.err(state, 'Not your turn.');
    }
    if (state.deadDiscardUsedThisTurn &&
        !state.config.assist.allowUnlimitedDeadDiscards) {
      return MoveResult.err(
        state,
        'You already replaced a dead card this turn. Play a live card next.',
      );
    }
    final hand = List<PlayingCard>.from(state.hands[playerId] ?? const []);
    if (handIndex < 0 || handIndex >= hand.length) {
      return MoveResult.err(state, 'Invalid card selection.');
    }
    final card = hand[handIndex];
    if (!isCardDead(state, card)) {
      return MoveResult.err(state, '${card.display} is still playable.');
    }

    hand.removeAt(handIndex);
    var nextState = state.copyWith(
      hands: {...state.hands, playerId: hand},
      handCounts: {...state.handCounts, playerId: hand.length},
      autoCleanedPile: [...state.autoCleanedPile, card],
      deadDiscardUsedThisTurn: true,
    );

    final drawRes = _drawReplacement(nextState);
    nextState = drawRes.state;
    if (drawRes.card != null) {
      hand.add(drawRes.card!);
      nextState = nextState.copyWith(
        hands: {...nextState.hands, playerId: hand},
        handCounts: {...nextState.handCounts, playerId: hand.length},
      );
    }

    final move = MoveRecord(
      type: MoveType.discardDead,
      playerId: playerId,
      team: current.team,
      card: card,
      cleanedCount: drawRes.cleanedCount,
    );

    nextState = nextState.copyWith(
      lastMove: move,
      history: [...nextState.history, move],
    );

    return MoveResult.ok(nextState);
  }

  Map<String, PlayerStats> _recordTurnTime(
    Map<String, PlayerStats> existing,
    String playerId,
    int? elapsedMs, {
    bool playedJack = false,
  }) {
    final current = existing[playerId] ?? const PlayerStats();
    return {
      ...existing,
      playerId: current.addTurn(elapsedMs, playedJack: playedJack),
    };
  }

  /// Passes the turn only when the current player genuinely has zero playable moves.
  MoveResult passTurnIfStuck(
    GameState state, {
    required String playerId,
    int? turnElapsedMs,
  }) {
    if (state.isGameOver) {
      return MoveResult.err(state, 'Game is already over.');
    }
    final current = state.currentPlayer;
    if (current.id != playerId) {
      return MoveResult.err(state, 'Not your turn.');
    }
    if (hasAnyPlayableMove(state, playerId)) {
      return MoveResult.err(state, 'You still have a playable card.');
    }

    final move = MoveRecord(
      type: MoveType.passNoMoves,
      playerId: playerId,
      team: current.team,
    );

    final updatedStats = turnElapsedMs == null
        ? state.playerStats
        : _recordTurnTime(state.playerStats, playerId, turnElapsedMs);

    var nextState = state.copyWith(
      currentPlayerIndex:
          (state.currentPlayerIndex + 1) % state.config.players.length,
      turnNumber: state.turnNumber + 1,
      deadDiscardUsedThisTurn: false,
      lastMove: move,
      history: [...state.history, move],
      playerStats: updatedStats,
    );
    if (_isStalemate(nextState)) {
      nextState = nextState.copyWith(isDraw: true);
    }
    return MoveResult.ok(nextState);
  }

  bool hasAnyPlayableMove(GameState state, String playerId) {
    final hand = state.hands[playerId] ?? const [];
    final player = state.config.players.firstWhere(
      (p) => p.id == playerId,
      orElse: () => state.currentPlayer,
    );
    for (final card in hand) {
      if (validTargetsForCard(state, card, player.team).isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  bool _isStalemate(GameState state) {
    if (state.drawPile.isNotEmpty) return false;
    for (final player in state.config.players) {
      if (hasAnyPlayableMove(state, player.id)) return false;
      final hand = state.hands[player.id] ?? const [];
      if (hand.any((c) => isCardDead(state, c)) && state.discardPile.isNotEmpty) {
        return false;
      }
    }
    return true;
  }

  int configWinTarget(GameState state) => state.config.sequencesToWin;

  // ---------------------------------------------------------------------------
  // Sequence detection (free corners + at-most-1 shared chip between sequences)
  // ---------------------------------------------------------------------------

  bool _matchesTeam(List<TeamId?> board, int row, int col, TeamId team) {
    if (BoardLayout.isCorner(row, col)) return true;
    return board[row * BoardLayout.size + col] == team;
  }

  bool _wouldCompleteSequenceWithPlacement(
    GameState state,
    BoardPos pos,
    TeamId team,
  ) {
    final simulated = List<TeamId?>.from(state.board);
    simulated[pos.index] = team;
    final updated = _detectAndLockSequences(simulated, state.sequences, team);
    return updated.length > state.sequences.length;
  }

  List<SequenceLine> _detectAndLockSequences(
    List<TeamId?> board,
    List<SequenceLine> existing,
    TeamId team,
  ) {
    final locked = List<SequenceLine>.from(existing);
    final teamLines = locked.where((l) => l.team == team).toList();

    for (var r = 0; r < BoardLayout.size; r++) {
      for (var c = 0; c < BoardLayout.size; c++) {
        for (final dir in _directions) {
          final dr = dir[0];
          final dc = dir[1];
          final endR = r + dr * 4;
          final endC = c + dc * 4;
          if (endR < 0 ||
              endR >= BoardLayout.size ||
              endC < 0 ||
              endC >= BoardLayout.size) {
            continue;
          }

          var allMatch = true;
          final cells = <BoardPos>[];
          for (var k = 0; k < 5; k++) {
            final nr = r + dr * k;
            final nc = c + dc * k;
            if (!_matchesTeam(board, nr, nc, team)) {
              allMatch = false;
              break;
            }
            cells.add(BoardPos(nr, nc));
          }
          if (!allMatch) continue;

          // Classic Sequence rule: two sequences may share at most 1 chip.
          final overlapsTooMuch = teamLines.any((line) {
            final shared = cells.where((p) => line.contains(p)).length;
            return shared >= 2;
          });
          if (!overlapsTooMuch) {
            final newLine = SequenceLine(team: team, cells: cells);
            locked.add(newLine);
            teamLines.add(newLine);
          }
        }
      }
    }

    return locked;
  }
}
