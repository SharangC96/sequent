import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sequent/main.dart';
import 'package:sequent/models/board_layout.dart';
import 'package:sequent/models/card.dart';
import 'package:sequent/models/game_config.dart';
import 'package:sequent/models/game_state.dart';
import 'package:sequent/multiplayer/game_controller.dart';
import 'package:sequent/multiplayer/game_transport.dart';
import 'package:sequent/storage/local_preferences.dart';
import 'package:sequent/ui/screens/game_screen.dart';
import 'package:sequent/ui/screens/lobby_screen.dart';
import 'package:sequent/ui/widgets/board_widget.dart';
import 'package:sequent/ui/widgets/game_stats_card.dart';

class _FixedStateController extends GameController {
  _FixedStateController(
    this._fixedState, {
    this.viewerIdOverride,
    this.canActOverride,
  }) : super(transport: _NoopTransport());

  final GameState _fixedState;
  final String? viewerIdOverride;
  final bool? canActOverride;

  @override
  GameState? get state => _fixedState;

  @override
  String? get viewerPlayerId =>
      viewerIdOverride ?? _fixedState.currentPlayer.id;

  @override
  bool get canActNow => canActOverride ?? super.canActNow;

  @override
  bool get privacyCurtainVisible => false;
}

class _NoopTransport implements GameTransport {
  @override
  Stream<TransportEvent> get events => const Stream.empty();
  @override
  Future<void> connectToHost(String address) async {}
  @override
  Future<void> disconnect() async {}
  @override
  void dispose() {}
  @override
  Future<List<BluetoothPeerDevice>> getPairedDevices() async => const [];
  @override
  Future<bool> isEnabled() async => false;
  @override
  Future<bool> isSupported() async => false;
  @override
  Future<bool> requestDiscoverable({int durationSeconds = 120}) async => false;
  @override
  Future<bool> requestEnable() async => false;
  @override
  Future<bool> requestPermissions() async => false;
  @override
  Future<void> sendToClient(String clientId, String line) async {}
  @override
  Future<void> sendToHost(String line) async {}
  @override
  Future<void> startDiscovery() async {}
  @override
  Future<void> startHost() async {}
  @override
  Future<void> stopDiscovery() async {}
  @override
  Future<void> stopHost() async {}
}

void main() {
  testWidgets('Home screen launches Pass & Play flow and starts board',
      (WidgetTester tester) async {
    final controller = GameController(transport: _NoopTransport());
    await tester.pumpWidget(SequentApp(controller: controller));

    expect(find.text('SEQUENT'), findsOneWidget);
    expect(find.text('Host Bluetooth Game'), findsOneWidget);
    expect(find.text('Join Bluetooth Game'), findsOneWidget);
    expect(find.text('Outline playable cards on board'), findsOneWidget);
    expect(find.text('Highlight dead cards in hand'), findsOneWidget);
    expect(find.text('Keep draw pile clean'), findsOneWidget);
    expect(find.text('No wild Jack sequence win'), findsOneWidget);

    await tester.tap(find.text('Pass & Play (1 Device, 2–12 Players)'));
    await tester.pumpAndSettle();

    expect(find.text('Pass & Play Lobby'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Start Sequent Game'),
      200,
    );
    await tester.tap(find.text('Start Sequent Game'));
    await tester.pumpAndSettle();

    // Privacy curtain appears first in Pass & Play mode.
    expect(find.text('Reveal My Hand & Outlines'), findsOneWidget);
    await tester.tap(find.text('Reveal My Hand & Outlines'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Tap a glowing space on the board'), findsOneWidget);
    expect(find.text('RECENT MOVES'), findsOneWidget);
    expect(find.text('R1'), findsOneWidget);
    expect(find.text('R10'), findsOneWidget);
    expect(find.text('C1'), findsOneWidget);
    expect(find.text('C10'), findsOneWidget);
  });

  testWidgets('Victory overlay can be dismissed and ledger shows Jack target card',
      (WidgetTester tester) async {
    final config = GameConfig(
      teamCount: 2,
      players: const [
        PlayerProfile(id: 'p1', name: 'Sharang', team: TeamId.emerald, isHost: true),
        PlayerProfile(id: 'p2', name: 'Sushmita', team: TeamId.cobalt),
      ],
    );
    final finishedState = GameState(
      config: config,
      board: List<TeamId?>.filled(BoardLayout.totalCells, null),
      hands: const {'p1': [], 'p2': []},
      handCounts: const {'p1': 0, 'p2': 0},
      drawPile: const [],
      discardPile: const [],
      autoCleanedPile: const [],
      sequences: const [],
      currentPlayerIndex: 0,
      turnNumber: 12,
      deadDiscardUsedThisTurn: false,
      drawPileCount: 40,
      winner: TeamId.emerald,
      playerStats: const {
        'p1': PlayerStats(totalTimeMs: 65000, turnsTaken: 5, jacksPlayed: 2),
        'p2': PlayerStats(totalTimeMs: 24500, turnsTaken: 5, jacksPlayed: 1),
      },
      history: [
        MoveRecord(
          type: MoveType.place,
          playerId: 'p1',
          team: TeamId.emerald,
          card: PlayingCard.parse('JD'),
          position: const BoardPos(6, 8), // 5H
          newSequences: 1,
        ),
      ],
      lastMove: MoveRecord(
        type: MoveType.place,
        playerId: 'p1',
        team: TeamId.emerald,
        card: PlayingCard.parse('JD'),
        position: const BoardPos(6, 8),
        newSequences: 1,
      ),
    );
    final controller = _FixedStateController(finishedState);

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Team Emerald Wins!'), findsOneWidget);
    expect(find.text('PLAYER STATS'), findsOneWidget);
    expect(find.text('JACKS'), findsOneWidget);
    expect(find.text('TOTAL'), findsOneWidget);
    expect(find.text('AVG'), findsOneWidget);
    expect(find.text('1m 05s'), findsOneWidget);
    expect(find.text('13.0s'), findsOneWidget);
    expect(find.text('24.5s'), findsOneWidget);
    expect(find.text('4.9s'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(GameStatsCard), matching: find.text('2')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byType(GameStatsCard), matching: find.text('1')),
      findsOneWidget,
    );
    expect(find.text('View Final Board'), findsOneWidget);
    expect(find.text('→ 5♥'), findsOneWidget);
    expect(find.text('R7·C9'), findsOneWidget);

    await tester.tap(find.text('View Final Board'));
    await tester.pumpAndSettle();

    expect(find.text('View Final Board'), findsNothing);
    expect(find.text('Results'), findsOneWidget);
    expect(find.text('Team Emerald Wins!'), findsOneWidget);

    await tester.tap(find.text('Results'));
    await tester.pumpAndSettle();
    expect(find.text('View Final Board'), findsOneWidget);
  });

  testWidgets('Direct board tap prompts once for confirmation preference',
      (WidgetTester tester) async {
    final controller = GameController(transport: _NoopTransport());
    controller.preparePassAndPlay(playerCount: 2);
    controller.setPrivacyCurtainEnabled(false);

    await tester.pumpWidget(SequentApp(controller: controller));
    await tester.tap(find.text('Pass & Play (1 Device, 2–12 Players)'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Start Sequent Game'), 200);
    await tester.tap(find.text('Start Sequent Game'));
    await tester.pumpAndSettle();

    final normalCard = controller.viewerHand.firstWhere((c) => !c.isJack);
    final idx = controller.viewerHand.indexOf(normalCard);
    expect(controller.hasChosenDirectTapMode, isFalse);

    // Invoke the BoardWidget tap directly for a matching open space without selecting from hand first.
    final boardWidget = tester.widget<BoardWidget>(find.byType(BoardWidget));
    final targetPos = BoardLayout.positionsFor(normalCard).first;
    expect(controller.resolveDirectTapCardIndex(targetPos), idx);

    boardWidget.onCellTap(targetPos);
    await tester.pumpAndSettle();

    expect(find.text('Confirm board taps?'), findsOneWidget);
    expect(find.text('Ask Every Time'), findsOneWidget);
    expect(find.text('Place Directly'), findsOneWidget);

    await tester.tap(find.text('Place Directly'));
    await tester.pumpAndSettle();

    expect(controller.hasChosenDirectTapMode, isTrue);
    expect(controller.confirmDirectPlacement, isFalse);
    expect(controller.state!.ownerAt(targetPos), TeamId.emerald);
    expect(controller.state!.history.length, 1);
  });

  test('Keeps own card outlines visible during opponent turn', () {
    final config = GameConfig(
      teamCount: 2,
      players: const [
        PlayerProfile(id: 'p1', name: 'Sharang', team: TeamId.emerald, isHost: true),
        PlayerProfile(id: 'p2', name: 'Sushmita', team: TeamId.cobalt),
      ],
    );
    final twoS = PlayingCard.parse('2S');
    final waitingState = GameState(
      config: config,
      board: List<TeamId?>.filled(BoardLayout.totalCells, null),
      hands: {
        'p1': [twoS],
        'p2': [PlayingCard.parse('3S')],
      },
      handCounts: const {'p1': 1, 'p2': 1},
      drawPile: const [],
      discardPile: const [],
      autoCleanedPile: const [],
      sequences: const [],
      currentPlayerIndex: 1, // Opponent's (Sushmita's) turn
      turnNumber: 4,
      deadDiscardUsedThisTurn: false,
      drawPileCount: 50,
    );

    final controller = _FixedStateController(
      waitingState,
      viewerIdOverride: 'p1',
      canActOverride: false,
    );

    expect(controller.canActNow, isFalse);
    expect(controller.viewerTeam, TeamId.emerald);
    expect(
      controller.currentAssistOverlay.handMatchingPositions,
      BoardLayout.positionsFor(twoS).toSet(),
    );
    expect(controller.currentAssistOverlay.selectedValidPositions, isEmpty);
  });

  test('Saves and restores player name across sessions', () async {
    final prefs = MemoryLocalPreferences();
    final first = GameController(
      transport: _NoopTransport(),
      preferences: prefs,
    );
    first.setLocalName('Sharang');
    await Future<void>.delayed(Duration.zero);

    final second = GameController(
      transport: _NoopTransport(),
      preferences: prefs,
    );
    await Future<void>.delayed(Duration.zero);
    expect(second.localName, 'Sharang');

    second.preparePassAndPlay(playerCount: 2);
    expect(second.lobbyPlayers.first.name, 'Sharang');
  });

  test('Locks game settings while a match is actively in progress', () {
    final controller = GameController(
      transport: _NoopTransport(),
      preferences: MemoryLocalPreferences(),
    );
    controller.preparePassAndPlay(playerCount: 2);
    expect(controller.isGameSettingsLocked, isFalse);

    controller.startGame();
    expect(controller.isGameSettingsLocked, isTrue);

    final before = controller.state!.config.assist;
    controller.updateAssistDefaults(
      before.copyWith(disallowWildJackSequenceCompletion: false),
    );
    expect(
      controller.state!.config.assist.disallowWildJackSequenceCompletion,
      isTrue,
    );
    expect(controller.lastError, contains('cannot be changed'));
  });

  testWidgets('Pass & Play lobby fits narrow 360px screen with no overflow',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = GameController(
      transport: _NoopTransport(),
      preferences: MemoryLocalPreferences(),
    );
    controller.setLocalName('Sharang');
    controller.preparePassAndPlay(playerCount: 4);

    await tester.pumpWidget(
      MaterialApp(
        home: LobbyScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 Teams · 2 to win'), findsOneWidget);
    expect(find.text('3 Teams · 1 to win'), findsOneWidget);
    expect(find.text('Players: 4'), findsOneWidget);
    expect(find.text('Sharang'), findsOneWidget);
  });
}
