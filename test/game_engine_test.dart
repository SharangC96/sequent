import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sequent/engine/game_engine.dart';
import 'package:sequent/models/board_layout.dart';
import 'package:sequent/models/card.dart';
import 'package:sequent/models/game_config.dart';
import 'package:sequent/models/game_state.dart';
import 'package:sequent/multiplayer/protocol.dart';

GameConfig _twoPlayerConfig({AssistSettings assist = const AssistSettings()}) {
  return GameConfig(
    teamCount: 2,
    assist: assist,
    players: const [
      PlayerProfile(id: 'p1', name: 'Alice', team: TeamId.emerald, isHost: true),
      PlayerProfile(id: 'p2', name: 'Bob', team: TeamId.cobalt),
    ],
  );
}

GameConfig _threePlayerConfig() {
  return const GameConfig(
    teamCount: 3,
    players: [
      PlayerProfile(id: 'p1', name: 'Alice', team: TeamId.emerald, isHost: true),
      PlayerProfile(id: 'p2', name: 'Bob', team: TeamId.cobalt),
      PlayerProfile(id: 'p3', name: 'Cara', team: TeamId.crimson),
    ],
  );
}

void main() {
  group('Board & deck integrity', () {
    test('has 4 free corners and exactly 2 occurrences of every non-Jack card', () {
      expect(BoardLayout.isCorner(0, 0), isTrue);
      expect(BoardLayout.isCorner(0, 9), isTrue);
      expect(BoardLayout.isCorner(9, 0), isTrue);
      expect(BoardLayout.isCorner(9, 9), isTrue);
      expect(BoardLayout.cardAtRC(0, 0), isNull);

      final counts = <PlayingCard, int>{};
      var nonNullCells = 0;
      for (var r = 0; r < BoardLayout.size; r++) {
        for (var c = 0; c < BoardLayout.size; c++) {
          final card = BoardLayout.cardAtRC(r, c);
          if (card == null) {
            expect(BoardLayout.isCorner(r, c), isTrue);
          } else {
            nonNullCells++;
            expect(card.isJack, isFalse, reason: 'Jacks must not appear on board');
            counts[card] = (counts[card] ?? 0) + 1;
          }
        }
      }

      expect(nonNullCells, 96);
      expect(counts.length, 48);
      for (final entry in counts.entries) {
        expect(entry.value, 2, reason: '${entry.key} should appear exactly twice');
      }
    });

    test('double deck has 104 cards with 4 one-eyed and 4 two-eyed Jacks', () {
      final deck = PlayingCard.buildDoubleDeck();
      expect(deck.length, 104);
      expect(deck.where((c) => c.isOneEyedJack).length, 4);
      expect(deck.where((c) => c.isTwoEyedJack).length, 4);
    });

    test('hand sizes follow official Sequence player counts', () {
      expect(GameConfig.handSizeForPlayerCount(2), 7);
      expect(GameConfig.handSizeForPlayerCount(3), 6);
      expect(GameConfig.handSizeForPlayerCount(4), 6);
      expect(GameConfig.handSizeForPlayerCount(6), 5);
      expect(GameConfig.handSizeForPlayerCount(8), 4);
      expect(GameConfig.handSizeForPlayerCount(9), 4);
      expect(GameConfig.handSizeForPlayerCount(10), 3);
      expect(GameConfig.handSizeForPlayerCount(12), 3);
    });
  });

  group('Assist #1: Board card outlining', () {
    test('outlines all open matching positions for cards in hand', () {
      final engine = GameEngine(random: Random(7));
      final base = engine.newGame(_twoPlayerConfig());
      final twoS = PlayingCard.parse('2S');
      final positions = BoardLayout.positionsFor(twoS);
      expect(positions.length, 2);

      final board = List<TeamId?>.from(base.board);
      board[positions.first.index] = TeamId.cobalt;

      final state = base.copyWith(
        board: board,
        hands: {
          'p1': [twoS, PlayingCard.parse('JD')],
          'p2': [PlayingCard.parse('3S')],
        },
      );

      final overlay = engine.computeAssistOverlay(state, 'p1', selectedHandIndex: 0);
      expect(overlay.handMatchingPositions, {positions.last});
      expect(overlay.selectedValidPositions, {positions.last});
      expect(overlay.deadCardIndices, isEmpty);

      // Two-eyed Jack highlights all open non-corner spaces (96 - 1 occupied = 95).
      final jackOverlay =
          engine.computeAssistOverlay(state, 'p1', selectedHandIndex: 1);
      expect(jackOverlay.selectedValidPositions.length, 95);
    });
  });

  group('Assist #2: Dead card detection & replacement', () {
    test('flags dead cards when both matching board spaces are occupied', () {
      final engine = GameEngine(random: Random(3));
      final base = engine.newGame(_twoPlayerConfig());
      final fiveH = PlayingCard.parse('5H');
      final fiveHPositions = BoardLayout.positionsFor(fiveH);

      final board = List<TeamId?>.from(base.board);
      for (final pos in fiveHPositions) {
        board[pos.index] = TeamId.cobalt;
      }

      final state = base.copyWith(
        board: board,
        hands: {
          'p1': [fiveH, PlayingCard.parse('2S')],
          'p2': [PlayingCard.parse('3S')],
        },
        drawPile: [PlayingCard.parse('9D')],
        drawPileCount: 1,
      );

      expect(engine.isCardDead(state, fiveH), isTrue);
      final overlay = engine.computeAssistOverlay(state, 'p1');
      expect(overlay.deadCardIndices, {0});

      final res = engine.discardDeadCard(state, playerId: 'p1', handIndex: 0);
      expect(res.isOk, isTrue);
      // Turn stays with Alice after replacing a dead card!
      expect(res.state.currentPlayer.id, 'p1');
      expect(res.state.hands['p1'], contains(PlayingCard.parse('9D')));
      expect(res.state.autoCleanedPile, contains(fiveH));
      expect(res.state.deadDiscardUsedThisTurn, isTrue);
    });

    test('blocks second dead discard in same turn under classic rule', () {
      final engine = GameEngine(random: Random(3));
      final base = engine.newGame(_twoPlayerConfig());
      final c1 = PlayingCard.parse('5H');
      final c2 = PlayingCard.parse('6H');
      final board = List<TeamId?>.from(base.board);
      for (final pos in [
        ...BoardLayout.positionsFor(c1),
        ...BoardLayout.positionsFor(c2),
      ]) {
        board[pos.index] = TeamId.cobalt;
      }

      final state = base.copyWith(
        board: board,
        hands: {
          'p1': [c1, c2],
          'p2': [PlayingCard.parse('3S')],
        },
        drawPile: [PlayingCard.parse('9D'), PlayingCard.parse('8D')],
        drawPileCount: 2,
      );

      final first = engine.discardDeadCard(state, playerId: 'p1', handIndex: 0);
      expect(first.isOk, isTrue);
      final second =
          engine.discardDeadCard(first.state, playerId: 'p1', handIndex: 0);
      expect(second.isOk, isFalse);
    });
  });

  group('Assist #3: Clean draw pile', () {
    test('auto-prunes dead cards from draw pile after placement and never prunes Jacks', () {
      final engine = GameEngine(random: Random(11));
      final base = engine.newGame(_twoPlayerConfig());
      final targetCard = PlayingCard.parse('2S');
      final positions = BoardLayout.positionsFor(targetCard);

      final board = List<TeamId?>.from(base.board);
      board[positions.first.index] = TeamId.cobalt;

      final state = base.copyWith(
        board: board,
        hands: {
          'p1': [targetCard],
          'p2': [PlayingCard.parse('3S')],
        },
        // Draw pile contains another copy of 2S (will become dead!) and a Jack (never dead!)
        drawPile: [
          PlayingCard.parse('JS'),
          targetCard,
          PlayingCard.parse('9C'),
        ],
        drawPileCount: 3,
      );

      final res = engine.playCard(
        state,
        playerId: 'p1',
        handIndex: 0,
        targetPos: positions.last,
      );
      expect(res.isOk, isTrue);
      expect(res.state.drawPile, isNot(contains(targetCard)));
      expect(res.state.drawPile, contains(PlayingCard.parse('JS')));
      expect(res.state.autoCleanedPile, contains(targetCard));
    });

    test('restores auto-cleaned card when One-Eyed Jack frees its space', () {
      final engine = GameEngine(random: Random(19));
      final base = engine.newGame(_twoPlayerConfig());
      final targetCard = PlayingCard.parse('4D');
      final positions = BoardLayout.positionsFor(targetCard);

      final board = List<TeamId?>.from(base.board);
      for (final p in positions) {
        board[p.index] = TeamId.cobalt;
      }

      final state = base.copyWith(
        board: board,
        hands: {
          'p1': [PlayingCard.parse('JS')],
          'p2': [PlayingCard.parse('3S')],
        },
        autoCleanedPile: [targetCard],
        drawPile: [PlayingCard.parse('2C')],
        drawPileCount: 1,
      );

      final res = engine.playCard(
        state,
        playerId: 'p1',
        handIndex: 0,
        targetPos: positions.first,
      );
      expect(res.isOk, isTrue);
      expect(res.state.ownerAt(positions.first), isNull);
      expect(res.state.autoCleanedPile, isNot(contains(targetCard)));
    });
  });

  group('Sequence detection, locking & victory', () {
    test('free corner counts as 5th chip and locks sequence against 1-eyed Jacks', () {
      final engine = GameEngine(random: Random(5));
      final base = engine.newGame(_threePlayerConfig());
      final board = List<TeamId?>.from(base.board);
      // Row 0: (0,0)=FREE, (0,1)=2S, (0,2)=3S, (0,3)=4S, (0,4)=5S
      board[const BoardPos(0, 1).index] = TeamId.emerald;
      board[const BoardPos(0, 2).index] = TeamId.emerald;
      board[const BoardPos(0, 3).index] = TeamId.emerald;

      final state = base.copyWith(
        board: board,
        hands: {
          'p1': [PlayingCard.parse('5S')],
          'p2': [PlayingCard.parse('JH')],
          'p3': [PlayingCard.parse('2C')],
        },
      );

      final res = engine.playCard(
        state,
        playerId: 'p1',
        handIndex: 0,
        targetPos: const BoardPos(0, 4),
      );
      expect(res.isOk, isTrue);
      expect(res.state.sequencesForTeam(TeamId.emerald), 1);
      expect(res.state.winner, TeamId.emerald);
      expect(res.state.lockedCells, contains(const BoardPos(0, 1)));
    });

    test('one-eyed Jack cannot remove a chip inside a locked completed sequence', () {
      final engine = GameEngine(random: Random(5));
      final base = engine.newGame(_twoPlayerConfig());
      final lockedLine = SequenceLine(
        team: TeamId.cobalt,
        cells: const [
          BoardPos(2, 2),
          BoardPos(2, 3),
          BoardPos(2, 4),
          BoardPos(2, 5),
          BoardPos(2, 6),
        ],
      );
      final board = List<TeamId?>.from(base.board);
      for (final p in lockedLine.cells) {
        board[p.index] = TeamId.cobalt;
      }
      // One unlocked cobalt chip outside the sequence
      const unlocked = BoardPos(5, 5);
      board[unlocked.index] = TeamId.cobalt;

      final state = base.copyWith(
        board: board,
        sequences: [lockedLine],
        hands: {
          'p1': [PlayingCard.parse('JS')],
          'p2': [PlayingCard.parse('3S')],
        },
      );

      final targets = engine.validTargetsForCard(
        state,
        PlayingCard.parse('JS'),
        TeamId.emerald,
      );
      expect(targets, {unlocked});
      expect(targets, isNot(contains(const BoardPos(2, 3))));
    });

    test('9-in-a-row counts as 2 sequences sharing 1 middle chip', () {
      final engine = GameEngine(random: Random(8));
      final base = engine.newGame(_twoPlayerConfig());
      final board = List<TeamId?>.from(base.board);
      // Row 1 cols 0..7 occupied by emerald, place col 8 (10H) to complete 9 in a row.
      for (var c = 0; c < 8; c++) {
        board[BoardPos(1, c).index] = TeamId.emerald;
      }

      final state = base.copyWith(
        board: board,
        hands: {
          'p1': [PlayingCard.parse('10H')],
          'p2': [PlayingCard.parse('3S')],
        },
      );

      final res = engine.playCard(
        state,
        playerId: 'p1',
        handIndex: 0,
        targetPos: const BoardPos(1, 8),
      );
      expect(res.isOk, isTrue);
      expect(res.state.sequencesForTeam(TeamId.emerald), 2);
      expect(res.state.winner, TeamId.emerald);
    });
  });

  group('Multiplayer protocol & sanitization', () {
    test('sanitized client snapshot hides opponent hands and draw pile', () {
      final engine = GameEngine(random: Random(2));
      final full = engine.newGame(_twoPlayerConfig());
      final sanitized = full.sanitizeForPlayer('p2');

      expect(sanitized.hands.keys, {'p2'});
      expect(sanitized.hands['p1'], isNull);
      expect(sanitized.handCounts['p1'], 7);
      expect(sanitized.drawPile, isEmpty);
      expect(sanitized.drawPileCount, full.drawPile.length);

      final line = WireMessage.stateSnapshot(sanitizedState: sanitized).encodeLine();
      final decoded = WireMessage.tryDecodeLine(line);
      expect(decoded, isNotNull);
      expect(decoded!.type, WireMessageType.stateSnapshot);
      final restored =
          GameState.fromJson(decoded.payload['state'] as Map<String, dynamic>);
      expect(restored.hands['p2']!.length, 7);
      expect(restored.drawPileCount, full.drawPile.length);
    });
  });

  group('House rule: disallowWildJackSequenceCompletion', () {
    test('blocks wild Jack from completing a sequence when enabled', () {
      final engine = GameEngine(random: Random(12));
      final blockedCfg = _twoPlayerConfig(
        assist: const AssistSettings(disallowWildJackSequenceCompletion: true),
      );
      final base = engine.newGame(blockedCfg);
      final board = List<TeamId?>.from(base.board);
      // Row 0: (0,0)=FREE, (0,1)=2S, (0,2)=3S, (0,3)=4S -> (0,4) completes a sequence!
      board[const BoardPos(0, 1).index] = TeamId.emerald;
      board[const BoardPos(0, 2).index] = TeamId.emerald;
      board[const BoardPos(0, 3).index] = TeamId.emerald;

      final state = base.copyWith(
        board: board,
        hands: {
          'p1': [PlayingCard.parse('JD')],
          'p2': [PlayingCard.parse('3S')],
        },
      );

      final finishingPos = const BoardPos(0, 4);
      final otherOpenPos = const BoardPos(5, 5);
      final targets = engine.validTargetsForCard(
        state,
        PlayingCard.parse('JD'),
        TeamId.emerald,
      );
      expect(targets, isNot(contains(finishingPos)));
      expect(targets, contains(otherOpenPos));

      final rejected = engine.playCard(
        state,
        playerId: 'p1',
        handIndex: 0,
        targetPos: finishingPos,
      );
      expect(rejected.isOk, isFalse);
      expect(rejected.error, contains('wild Jack cannot complete a sequence'));

      final allowed = engine.playCard(
        state,
        playerId: 'p1',
        handIndex: 0,
        targetPos: otherOpenPos,
      );
      expect(allowed.isOk, isTrue);
      expect(allowed.state.ownerAt(otherOpenPos), TeamId.emerald);
    });

    test('allows wild Jack to complete a sequence when rule is explicitly disabled', () {
      final engine = GameEngine(random: Random(12));
      final base = engine.newGame(
        _twoPlayerConfig(
          assist: const AssistSettings(disallowWildJackSequenceCompletion: false),
        ),
      );
      final board = List<TeamId?>.from(base.board);
      board[const BoardPos(0, 1).index] = TeamId.emerald;
      board[const BoardPos(0, 2).index] = TeamId.emerald;
      board[const BoardPos(0, 3).index] = TeamId.emerald;

      final state = base.copyWith(
        board: board,
        hands: {
          'p1': [PlayingCard.parse('JC')],
          'p2': [PlayingCard.parse('3S')],
        },
      );

      final res = engine.playCard(
        state,
        playerId: 'p1',
        handIndex: 0,
        targetPos: const BoardPos(0, 4),
      );
      expect(res.isOk, isTrue);
      expect(res.state.sequencesForTeam(TeamId.emerald), 1);
    });

    test('AssistSettings defaults disallowWildJackSequenceCompletion to true and serializes', () {
      expect(const AssistSettings().disallowWildJackSequenceCompletion, isTrue);
      expect(AssistSettings.fromJson(const {}).disallowWildJackSequenceCompletion, isTrue);

      const disabled = AssistSettings(disallowWildJackSequenceCompletion: false);
      final decoded = AssistSettings.fromJson(disabled.toJson());
      expect(decoded.disallowWildJackSequenceCompletion, isFalse);
    });
  });

  group('Player stats: timing & Jacks played', () {
    test('records total time, average time, and Jack plays (wild and remove)', () {
      final engine = GameEngine(random: Random(9));
      final base = engine.newGame(_twoPlayerConfig());
      final state = base.copyWith(
        hands: {
          'p1': [PlayingCard.parse('JD'), PlayingCard.parse('2S')],
          'p2': [PlayingCard.parse('JS')],
        },
      );

      // p1 plays a wild Jack in 4.2s.
      final r1 = engine.playCard(
        state,
        playerId: 'p1',
        handIndex: 0,
        targetPos: const BoardPos(5, 5),
        turnElapsedMs: 4200,
      );
      expect(r1.isOk, isTrue);
      expect(r1.state.statsForPlayer('p1').totalTimeMs, 4200);
      expect(r1.state.statsForPlayer('p1').turnsTaken, 1);
      expect(r1.state.statsForPlayer('p1').jacksPlayed, 1);

      // p2 removes p1's chip with a one-eyed Jack in 9.8s.
      final r2 = engine.playCard(
        r1.state,
        playerId: 'p2',
        handIndex: 0,
        targetPos: const BoardPos(5, 5),
        turnElapsedMs: 9800,
      );
      expect(r2.isOk, isTrue);
      expect(r2.state.statsForPlayer('p2').totalTimeMs, 9800);
      expect(r2.state.statsForPlayer('p2').jacksPlayed, 1);

      // p1 plays a normal card in 6.0s -> total 10.2s, avg 5.1s, still 1 Jack.
      final normalIdx =
          r2.state.hands['p1']!.indexWhere((c) => c == PlayingCard.parse('2S'));
      final r3 = engine.playCard(
        r2.state,
        playerId: 'p1',
        handIndex: normalIdx,
        targetPos: BoardLayout.positionsFor(PlayingCard.parse('2S')).first,
        turnElapsedMs: 6000,
      );
      expect(r3.isOk, isTrue);
      final p1Stats = r3.state.statsForPlayer('p1');
      expect(p1Stats.totalTimeMs, 10200);
      expect(p1Stats.turnsTaken, 2);
      expect(p1Stats.averageDuration.inMilliseconds, 5100);
      expect(p1Stats.jacksPlayed, 1);

      // Sanitized multiplayer snapshot preserves stats through JSON roundtrip.
      final sanitized = r3.state.sanitizeForPlayer('p2');
      final decoded = GameState.fromJson(sanitized.toJson());
      expect(decoded.statsForPlayer('p1').totalTimeMs, 10200);
      expect(decoded.statsForPlayer('p1').jacksPlayed, 1);
      expect(decoded.statsForPlayer('p2').jacksPlayed, 1);
    });
  });
}
