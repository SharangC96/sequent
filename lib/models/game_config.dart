/// Game configuration, team setup, player slots, and smart assist toggles.
enum TeamId {
  emerald(0, 'Emerald'),
  cobalt(1, 'Cobalt'),
  crimson(2, 'Crimson');

  const TeamId(this.indexValue, this.label);

  final int indexValue;
  final String label;

  static TeamId fromIndex(int index) =>
      TeamId.values.firstWhere((t) => t.indexValue == index);
}

enum GameMode {
  passAndPlay,
  bluetoothHost,
  bluetoothClient,
}

class AssistSettings {
  const AssistSettings({
    this.outlineHandCards = true,
    this.highlightDeadCards = true,
    this.autoCleanDrawPile = true,
    this.restoreCleanedOnJackRemove = true,
    this.allowUnlimitedDeadDiscards = false,
    this.disallowWildJackSequenceCompletion = true,
  });

  /// Assist #1: Outline open matching board spaces for cards in the active player's hand.
  final bool outlineHandCards;

  /// Assist #2: Highlight dead cards (both board spaces occupied) in hand for quick discard.
  final bool highlightDeadCards;

  /// Assist #3: Proactively prune dead cards from the draw pile so they are never drawn.
  final bool autoCleanDrawPile;

  /// If a One-Eyed Jack frees up a space for a previously pruned dead card,
  /// return that card to the draw pile and reshuffle.
  final bool restoreCleanedOnJackRemove;

  /// Classic rule allows discarding 1 dead card per turn before playing a live card.
  /// If true, players can discard all dead cards in hand before playing.
  final bool allowUnlimitedDeadDiscards;

  /// House rule: when enabled (default), a Two-Eyed (wild) Jack cannot be placed
  /// on a space that would complete a 5-in-a-row sequence.
  final bool disallowWildJackSequenceCompletion;

  AssistSettings copyWith({
    bool? outlineHandCards,
    bool? highlightDeadCards,
    bool? autoCleanDrawPile,
    bool? restoreCleanedOnJackRemove,
    bool? allowUnlimitedDeadDiscards,
    bool? disallowWildJackSequenceCompletion,
  }) {
    return AssistSettings(
      outlineHandCards: outlineHandCards ?? this.outlineHandCards,
      highlightDeadCards: highlightDeadCards ?? this.highlightDeadCards,
      autoCleanDrawPile: autoCleanDrawPile ?? this.autoCleanDrawPile,
      restoreCleanedOnJackRemove:
          restoreCleanedOnJackRemove ?? this.restoreCleanedOnJackRemove,
      allowUnlimitedDeadDiscards:
          allowUnlimitedDeadDiscards ?? this.allowUnlimitedDeadDiscards,
      disallowWildJackSequenceCompletion: disallowWildJackSequenceCompletion ??
          this.disallowWildJackSequenceCompletion,
    );
  }

  Map<String, dynamic> toJson() => {
        'outlineHandCards': outlineHandCards,
        'highlightDeadCards': highlightDeadCards,
        'autoCleanDrawPile': autoCleanDrawPile,
        'restoreCleanedOnJackRemove': restoreCleanedOnJackRemove,
        'allowUnlimitedDeadDiscards': allowUnlimitedDeadDiscards,
        'disallowWildJackSequenceCompletion':
            disallowWildJackSequenceCompletion,
      };

  static AssistSettings fromJson(Map<String, dynamic> json) => AssistSettings(
        outlineHandCards: json['outlineHandCards'] as bool? ?? true,
        highlightDeadCards: json['highlightDeadCards'] as bool? ?? true,
        autoCleanDrawPile: json['autoCleanDrawPile'] as bool? ?? true,
        restoreCleanedOnJackRemove:
            json['restoreCleanedOnJackRemove'] as bool? ?? true,
        allowUnlimitedDeadDiscards:
            json['allowUnlimitedDeadDiscards'] as bool? ?? false,
        disallowWildJackSequenceCompletion:
            json['disallowWildJackSequenceCompletion'] as bool? ?? true,
      );
}

class PlayerProfile {
  const PlayerProfile({
    required this.id,
    required this.name,
    required this.team,
    this.isHost = false,
  });

  final String id;
  final String name;
  final TeamId team;
  final bool isHost;

  PlayerProfile copyWith({
    String? id,
    String? name,
    TeamId? team,
    bool? isHost,
  }) {
    return PlayerProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      team: team ?? this.team,
      isHost: isHost ?? this.isHost,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'team': team.indexValue,
        'isHost': isHost,
      };

  static PlayerProfile fromJson(Map<String, dynamic> json) => PlayerProfile(
        id: json['id'] as String,
        name: json['name'] as String,
        team: TeamId.fromIndex(json['team'] as int),
        isHost: json['isHost'] as bool? ?? false,
      );
}

class GameConfig {
  const GameConfig({
    required this.players,
    required this.teamCount,
    this.assist = const AssistSettings(),
  });

  final List<PlayerProfile> players;
  final int teamCount;
  final AssistSettings assist;

  /// Official Sequence win condition: 2 sequences for 2 teams, 1 sequence for 3 teams.
  int get sequencesToWin => teamCount == 2 ? 2 : 1;

  /// Official Sequence hand size by player count (supports 2–12 players).
  static int handSizeForPlayerCount(int count) {
    if (count <= 2) return 7;
    if (count <= 4) return 6;
    if (count <= 6) return 5;
    if (count <= 9) return 4;
    return 3;
  }

  /// Interleaves teams in turn order so teammates don't act back-to-back.
  static List<PlayerProfile> assignBalancedTeams(
    List<PlayerProfile> rawPlayers,
    int teamCount,
  ) {
    final teams = TeamId.values.take(teamCount).toList();
    return [
      for (var i = 0; i < rawPlayers.length; i++)
        rawPlayers[i].copyWith(team: teams[i % teams.length]),
    ];
  }

  Map<String, dynamic> toJson() => {
        'players': players.map((p) => p.toJson()).toList(),
        'teamCount': teamCount,
        'assist': assist.toJson(),
      };

  static GameConfig fromJson(Map<String, dynamic> json) => GameConfig(
        players: (json['players'] as List<dynamic>)
            .map((p) => PlayerProfile.fromJson(p as Map<String, dynamic>))
            .toList(),
        teamCount: json['teamCount'] as int,
        assist: AssistSettings.fromJson(
          (json['assist'] as Map<String, dynamic>?) ?? const {},
        ),
      );
}
