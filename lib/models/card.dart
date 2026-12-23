/// Playing card model for Sequent (standard 52-card deck × 2 = 104 cards).
enum Suit {
  spades('S', '♠', false),
  hearts('H', '♥', true),
  diamonds('D', '♦', true),
  clubs('C', '♣', false);

  const Suit(this.code, this.symbol, this.isRed);

  final String code;
  final String symbol;
  final bool isRed;

  static Suit fromCode(String code) {
    return Suit.values.firstWhere((s) => s.code == code);
  }
}

enum Rank {
  two('2'),
  three('3'),
  four('4'),
  five('5'),
  six('6'),
  seven('7'),
  eight('8'),
  nine('9'),
  ten('10'),
  jack('J'),
  queen('Q'),
  king('K'),
  ace('A');

  const Rank(this.label);

  final String label;

  static Rank fromLabel(String label) {
    return Rank.values.firstWhere((r) => r.label == label);
  }
}

enum JackType {
  none,
  /// One-eyed Jacks (J♠, J♥) remove an opponent's chip not in a completed sequence.
  oneEyedRemove,
  /// Two-eyed Jacks (J♣, J♦) are wild and place a chip on any open space.
  twoEyedWild,
}

class PlayingCard {
  const PlayingCard({
    required this.suit,
    required this.rank,
  });

  final Suit suit;
  final Rank rank;

  /// Canonical short code like "AS", "10H", "JD".
  String get code => '${rank.label}${suit.code}';

  /// Display string like "A♠", "10♥", "J♦".
  String get display => '${rank.label}${suit.symbol}';

  bool get isJack => rank == Rank.jack;

  JackType get jackType {
    if (!isJack) return JackType.none;
    if (suit == Suit.spades || suit == Suit.hearts) {
      return JackType.oneEyedRemove;
    }
    return JackType.twoEyedWild;
  }

  bool get isOneEyedJack => jackType == JackType.oneEyedRemove;
  bool get isTwoEyedJack => jackType == JackType.twoEyedWild;

  /// Parses codes like "2S", "10H", "QD".
  static PlayingCard parse(String code) {
    final trimmed = code.trim().toUpperCase();
    if (trimmed.length < 2) {
      throw FormatException('Invalid card code: $code');
    }
    final suitCode = trimmed.substring(trimmed.length - 1);
    final rankLabel = trimmed.substring(0, trimmed.length - 1);
    return PlayingCard(
      suit: Suit.fromCode(suitCode),
      rank: Rank.fromLabel(rankLabel),
    );
  }

  /// Creates a standard 104-card Sequent double deck.
  static List<PlayingCard> buildDoubleDeck() {
    final deck = <PlayingCard>[];
    for (var copy = 0; copy < 2; copy++) {
      for (final suit in Suit.values) {
        for (final rank in Rank.values) {
          deck.add(PlayingCard(suit: suit, rank: rank));
        }
      }
    }
    return deck;
  }

  Map<String, dynamic> toJson() => {'c': code};

  static PlayingCard fromJson(dynamic json) {
    if (json is String) return PlayingCard.parse(json);
    if (json is Map<String, dynamic>) {
      return PlayingCard.parse(json['c'] as String);
    }
    throw FormatException('Cannot decode PlayingCard from $json');
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayingCard && suit == other.suit && rank == other.rank;

  @override
  int get hashCode => Object.hash(suit, rank);

  @override
  String toString() => code;
}

/// Unique position on the 10×10 board.
class BoardPos {
  const BoardPos(this.row, this.col);

  final int row;
  final int col;

  int get index => row * 10 + col;

  static BoardPos fromIndex(int index) => BoardPos(index ~/ 10, index % 10);

  Map<String, dynamic> toJson() => {'r': row, 'c': col};

  static BoardPos fromJson(Map<String, dynamic> json) =>
      BoardPos(json['r'] as int, json['c'] as int);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BoardPos && row == other.row && col == other.col;

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => '($row,$col)';
}
