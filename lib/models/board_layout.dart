import 'card.dart';

/// Canonical 10×10 Sequent board layout.
///
/// The 4 corners (`null`) are wild/FREE spaces for all teams.
/// Every non-Jack card appears **exactly twice** (48 × 2 + 4 = 100 spaces).
class BoardLayout {
  BoardLayout._();

  static const int size = 10;
  static const int totalCells = size * size;

  static const List<List<String?>> _rawGrid = [
    [null, '2S', '3S', '4S', '5S', '6S', '7S', '8S', '9S', null],
    ['6C', '5C', '4C', '3C', '2C', 'AH', 'KH', 'QH', '10H', '10S'],
    ['7C', 'AS', '2D', '3D', '4D', '5D', '6D', '7D', '9H', 'QS'],
    ['8C', 'KS', '6C', '5C', '4C', '3C', '2C', '8D', '8H', 'KS'],
    ['9C', 'QS', '7C', '6H', '5H', '4H', 'AH', '9D', '7H', 'AS'],
    ['10C', '10S', '8C', '7H', '2H', '3H', 'KH', '10D', '6H', '2D'],
    ['QC', '9S', '9C', '8H', '9H', '10H', 'QH', 'QD', '5H', '3D'],
    ['KC', '8S', '10C', 'QC', 'KC', 'AC', 'AD', 'KD', '4H', '4D'],
    ['AC', '7S', '6S', '5S', '4S', '3S', '2S', '2H', '3H', '5D'],
    [null, 'AD', 'KD', 'QD', '10D', '9D', '8D', '7D', '6D', null],
  ];

  static final List<List<PlayingCard?>> grid = List.unmodifiable(
    _rawGrid.map(
      (row) => List<PlayingCard?>.unmodifiable(
        row.map((code) => code == null ? null : PlayingCard.parse(code)),
      ),
    ),
  );

  static final Map<PlayingCard, List<BoardPos>> _positionsByCard = _buildIndex();

  static Map<PlayingCard, List<BoardPos>> _buildIndex() {
    final map = <PlayingCard, List<BoardPos>>{};
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        final card = grid[r][c];
        if (card != null) {
          map.putIfAbsent(card, () => []).add(BoardPos(r, c));
        }
      }
    }
    return map.map((k, v) => MapEntry(k, List.unmodifiable(v)));
  }

  static bool isCorner(int row, int col) =>
      (row == 0 || row == size - 1) && (col == 0 || col == size - 1);

  static PlayingCard? cardAt(BoardPos pos) => grid[pos.row][pos.col];

  static PlayingCard? cardAtRC(int row, int col) => grid[row][col];

  /// Returns the two board positions matching a non-Jack [card],
  /// or an empty list for Jacks.
  static List<BoardPos> positionsFor(PlayingCard card) =>
      _positionsByCard[card] ?? const [];

  static Iterable<PlayingCard> get allBoardCards => _positionsByCard.keys;
}
