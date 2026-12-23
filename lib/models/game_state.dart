import 'card.dart';
import 'game_config.dart';

/// A locked 5-in-a-row sequence belonging to a team.
class SequenceLine {
  const SequenceLine({
    required this.team,
    required this.cells,
  });

  final TeamId team;
  final List<BoardPos> cells;

  bool contains(BoardPos pos) => cells.contains(pos);

  Map<String, dynamic> toJson() => {
        'team': team.indexValue,
        'cells': cells.map((p) => p.toJson()).toList(),
      };

  static SequenceLine fromJson(Map<String, dynamic> json) => SequenceLine(
        team: TeamId.fromIndex(json['team'] as int),
        cells: (json['cells'] as List<dynamic>)
            .map((c) => BoardPos.fromJson(c as Map<String, dynamic>))
            .toList(),
      );
}

enum MoveType {
  place,
  remove,
  discardDead,
  passNoMoves,
}

class MoveRecord {
  const MoveRecord({
    required this.type,
    required this.playerId,
    required this.team,
    this.card,
    this.position,
    this.cleanedCount = 0,
    this.newSequences = 0,
  });

  final MoveType type;
  final String playerId;
  final TeamId team;
  final PlayingCard? card;
  final BoardPos? position;
  final int cleanedCount;
  final int newSequences;

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'playerId': playerId,
        'team': team.indexValue,
        if (card != null) 'card': card!.code,
        if (position != null) 'pos': position!.toJson(),
        'cleaned': cleanedCount,
        'newSeq': newSequences,
      };

  static MoveRecord fromJson(Map<String, dynamic> json) => MoveRecord(
        type: MoveType.values.firstWhere((t) => t.name == json['type']),
        playerId: json['playerId'] as String,
        team: TeamId.fromIndex(json['team'] as int),
        card: json['card'] != null
            ? PlayingCard.parse(json['card'] as String)
            : null,
        position: json['pos'] != null
            ? BoardPos.fromJson(json['pos'] as Map<String, dynamic>)
            : null,
        cleanedCount: json['cleaned'] as int? ?? 0,
        newSequences: json['newSeq'] as int? ?? 0,
      );
}

/// Per-player turn timing and Jack usage statistics accumulated across a game.
class PlayerStats {
  const PlayerStats({
    this.totalTimeMs = 0,
    this.turnsTaken = 0,
    this.jacksPlayed = 0,
  });

  final int totalTimeMs;
  final int turnsTaken;
  final int jacksPlayed;

  Duration get totalDuration => Duration(milliseconds: totalTimeMs);

  double get averageTimeMs => turnsTaken == 0 ? 0 : totalTimeMs / turnsTaken;

  Duration get averageDuration => turnsTaken == 0
      ? Duration.zero
      : Duration(milliseconds: averageTimeMs.round());

  PlayerStats addTurn(int? elapsedMs, {bool playedJack = false}) {
    final hasTime = elapsedMs != null;
    final safeMs = (elapsedMs ?? 0) < 0 ? 0 : (elapsedMs ?? 0);
    return PlayerStats(
      totalTimeMs: totalTimeMs + (hasTime ? safeMs : 0),
      turnsTaken: turnsTaken + (hasTime ? 1 : 0),
      jacksPlayed: jacksPlayed + (playedJack ? 1 : 0),
    );
  }

  Map<String, dynamic> toJson() => {
        't': totalTimeMs,
        'n': turnsTaken,
        'j': jacksPlayed,
      };

  static PlayerStats fromJson(Map<String, dynamic> json) => PlayerStats(
        totalTimeMs: json['t'] as int? ?? 0,
        turnsTaken: json['n'] as int? ?? 0,
        jacksPlayed: json['j'] as int? ?? 0,
      );
}

/// Complete immutable game state (authoritative on host / pass-and-play device).
class GameState {
  const GameState({
    required this.config,
    required this.board,
    required this.hands,
    required this.handCounts,
    required this.drawPile,
    required this.discardPile,
    required this.autoCleanedPile,
    required this.sequences,
    required this.currentPlayerIndex,
    required this.turnNumber,
    required this.deadDiscardUsedThisTurn,
    required this.drawPileCount,
    this.winner,
    this.isDraw = false,
    this.lastMove,
    this.history = const [],
    this.playerStats = const {},
  });

  final GameConfig config;

  /// Flattened 100-cell board (`row * 10 + col`), value is occupying [TeamId] or null.
  final List<TeamId?> board;

  /// Private hands keyed by player ID.
  /// In multiplayer client snapshots, only the receiving player's hand is populated.
  final Map<String, List<PlayingCard>> hands;

  /// Public hand counts for every player ID.
  final Map<String, int> handCounts;

  /// Hidden draw pile (empty in sanitized client snapshots).
  final List<PlayingCard> drawPile;

  /// Public discard pile of played/manually discarded cards.
  final List<PlayingCard> discardPile;

  /// Dead cards proactively pruned from the draw pile (Assist #3).
  final List<PlayingCard> autoCleanedPile;

  /// All locked completed 5-in-a-row sequences.
  final List<SequenceLine> sequences;

  final int currentPlayerIndex;
  final int turnNumber;
  final bool deadDiscardUsedThisTurn;

  /// Public count of remaining cards in draw pile (synced even when `drawPile` is hidden).
  final int drawPileCount;

  final TeamId? winner;
  final bool isDraw;
  final MoveRecord? lastMove;
  final List<MoveRecord> history;

  /// Cumulative turn timing statistics keyed by player ID.
  final Map<String, PlayerStats> playerStats;

  bool get isGameOver => winner != null || isDraw;

  PlayerProfile get currentPlayer => config.players[currentPlayerIndex];

  TeamId? ownerAt(BoardPos pos) => board[pos.index];

  TeamId? ownerAtRC(int row, int col) => board[row * 10 + col];

  int sequencesForTeam(TeamId team) =>
      sequences.where((s) => s.team == team).length;

  PlayerStats statsForPlayer(String playerId) =>
      playerStats[playerId] ?? const PlayerStats();

  /// All cells belonging to any completed sequence (cannot be removed by 1-eyed Jacks).
  Set<BoardPos> get lockedCells {
    final locked = <BoardPos>{};
    for (final seq in sequences) {
      locked.addAll(seq.cells);
    }
    return locked;
  }

  /// Creates a sanitized copy for a specific Bluetooth client so opponents
  /// cannot inspect other players' hands or the upcoming draw pile.
  GameState sanitizeForPlayer(String viewerPlayerId) {
    return GameState(
      config: config,
      board: board,
      hands: {
        if (hands.containsKey(viewerPlayerId))
          viewerPlayerId: List<PlayingCard>.from(hands[viewerPlayerId]!),
      },
      handCounts: handCounts,
      drawPile: const [],
      discardPile: discardPile,
      autoCleanedPile: autoCleanedPile,
      sequences: sequences,
      currentPlayerIndex: currentPlayerIndex,
      turnNumber: turnNumber,
      deadDiscardUsedThisTurn: deadDiscardUsedThisTurn,
      drawPileCount: drawPile.length,
      winner: winner,
      isDraw: isDraw,
      lastMove: lastMove,
      history: history.length <= 30
          ? history
          : history.sublist(history.length - 30),
      playerStats: playerStats,
    );
  }

  GameState copyWith({
    GameConfig? config,
    List<TeamId?>? board,
    Map<String, List<PlayingCard>>? hands,
    Map<String, int>? handCounts,
    List<PlayingCard>? drawPile,
    List<PlayingCard>? discardPile,
    List<PlayingCard>? autoCleanedPile,
    List<SequenceLine>? sequences,
    int? currentPlayerIndex,
    int? turnNumber,
    bool? deadDiscardUsedThisTurn,
    int? drawPileCount,
    TeamId? winner,
    bool clearWinner = false,
    bool? isDraw,
    MoveRecord? lastMove,
    List<MoveRecord>? history,
    Map<String, PlayerStats>? playerStats,
  }) {
    return GameState(
      config: config ?? this.config,
      board: board ?? this.board,
      hands: hands ?? this.hands,
      handCounts: handCounts ?? this.handCounts,
      drawPile: drawPile ?? this.drawPile,
      discardPile: discardPile ?? this.discardPile,
      autoCleanedPile: autoCleanedPile ?? this.autoCleanedPile,
      sequences: sequences ?? this.sequences,
      currentPlayerIndex: currentPlayerIndex ?? this.currentPlayerIndex,
      turnNumber: turnNumber ?? this.turnNumber,
      deadDiscardUsedThisTurn:
          deadDiscardUsedThisTurn ?? this.deadDiscardUsedThisTurn,
      drawPileCount: drawPileCount ?? this.drawPileCount,
      winner: clearWinner ? null : (winner ?? this.winner),
      isDraw: isDraw ?? this.isDraw,
      lastMove: lastMove ?? this.lastMove,
      history: history ?? this.history,
      playerStats: playerStats ?? this.playerStats,
    );
  }

  Map<String, dynamic> toJson() => {
        'config': config.toJson(),
        'board': board.map((t) => t?.indexValue).toList(),
        'hands': hands.map(
          (playerId, cards) =>
              MapEntry(playerId, cards.map((c) => c.code).toList()),
        ),
        'handCounts': handCounts,
        'drawPileCount': drawPileCount,
        'discardPile': discardPile.map((c) => c.code).toList(),
        'autoCleanedPile': autoCleanedPile.map((c) => c.code).toList(),
        'sequences': sequences.map((s) => s.toJson()).toList(),
        'currentPlayerIndex': currentPlayerIndex,
        'turnNumber': turnNumber,
        'deadDiscardUsedThisTurn': deadDiscardUsedThisTurn,
        if (winner != null) 'winner': winner!.indexValue,
        'isDraw': isDraw,
        if (lastMove != null) 'lastMove': lastMove!.toJson(),
        'history': history.map((m) => m.toJson()).toList(),
        'playerStats': playerStats.map((k, v) => MapEntry(k, v.toJson())),
      };

  static GameState fromJson(Map<String, dynamic> json) {
    final handsRaw = (json['hands'] as Map<String, dynamic>?) ?? const {};
    final countsRaw =
        (json['handCounts'] as Map<String, dynamic>?) ?? const {};
    final statsRaw =
        (json['playerStats'] as Map<String, dynamic>?) ?? const {};
    return GameState(
      config: GameConfig.fromJson(json['config'] as Map<String, dynamic>),
      board: (json['board'] as List<dynamic>)
          .map((v) => v == null ? null : TeamId.fromIndex(v as int))
          .toList(),
      hands: handsRaw.map(
        (k, v) => MapEntry(
          k,
          (v as List<dynamic>).map((c) => PlayingCard.parse(c as String)).toList(),
        ),
      ),
      handCounts: countsRaw.map((k, v) => MapEntry(k, v as int)),
      drawPile: const [],
      discardPile: ((json['discardPile'] as List<dynamic>?) ?? const [])
          .map((c) => PlayingCard.parse(c as String))
          .toList(),
      autoCleanedPile:
          ((json['autoCleanedPile'] as List<dynamic>?) ?? const [])
              .map((c) => PlayingCard.parse(c as String))
              .toList(),
      sequences: ((json['sequences'] as List<dynamic>?) ?? const [])
          .map((s) => SequenceLine.fromJson(s as Map<String, dynamic>))
          .toList(),
      currentPlayerIndex: json['currentPlayerIndex'] as int,
      turnNumber: json['turnNumber'] as int,
      deadDiscardUsedThisTurn:
          json['deadDiscardUsedThisTurn'] as bool? ?? false,
      drawPileCount: json['drawPileCount'] as int? ?? 0,
      winner: json['winner'] != null
          ? TeamId.fromIndex(json['winner'] as int)
          : null,
      isDraw: json['isDraw'] as bool? ?? false,
      lastMove: json['lastMove'] != null
          ? MoveRecord.fromJson(json['lastMove'] as Map<String, dynamic>)
          : null,
      history: ((json['history'] as List<dynamic>?) ?? const [])
          .map((m) => MoveRecord.fromJson(m as Map<String, dynamic>))
          .toList(),
      playerStats: statsRaw.map(
        (k, v) => MapEntry(
          k,
          PlayerStats.fromJson(v as Map<String, dynamic>),
        ),
      ),
    );
  }
}
