import 'package:flutter_test/flutter_test.dart';
import 'package:sequent/main.dart';
import 'package:sequent/models/board_layout.dart';
import 'package:sequent/models/game_config.dart';
import 'package:sequent/multiplayer/game_controller.dart';
import 'package:sequent/multiplayer/game_transport.dart';
import 'package:sequent/ui/widgets/board_widget.dart';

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
}
