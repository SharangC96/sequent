import 'dart:convert';

import '../models/card.dart';
import '../models/game_config.dart';
import '../models/game_state.dart';

/// Protocol version for local Bluetooth RFCOMM JSON-line messages.
const int kProtocolVersion = 1;

enum WireMessageType {
  hello,
  lobbyState,
  startGame,
  gameAction,
  stateSnapshot,
  error,
  leave,
}

enum GameActionKind {
  playCard,
  discardDead,
  passNoMoves,
}

class WireMessage {
  const WireMessage({
    required this.type,
    required this.payload,
    this.version = kProtocolVersion,
  });

  final WireMessageType type;
  final Map<String, dynamic> payload;
  final int version;

  String encodeLine() => '${jsonEncode({
        'v': version,
        't': type.name,
        'p': payload,
      })}\n';

  static WireMessage? tryDecodeLine(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return null;
    try {
      final map = jsonDecode(trimmed) as Map<String, dynamic>;
      final typeName = map['t'] as String?;
      if (typeName == null) return null;
      final type = WireMessageType.values.firstWhere((e) => e.name == typeName);
      return WireMessage(
        type: type,
        version: map['v'] as int? ?? kProtocolVersion,
        payload: (map['p'] as Map<String, dynamic>?) ?? const {},
      );
    } catch (_) {
      return null;
    }
  }

  static WireMessage hello({required String playerId, required String name}) =>
      WireMessage(
        type: WireMessageType.hello,
        payload: {'playerId': playerId, 'name': name},
      );

  static WireMessage lobbyState({
    required List<PlayerProfile> players,
    required int teamCount,
    required AssistSettings assist,
  }) =>
      WireMessage(
        type: WireMessageType.lobbyState,
        payload: {
          'players': players.map((p) => p.toJson()).toList(),
          'teamCount': teamCount,
          'assist': assist.toJson(),
        },
      );

  static WireMessage startGame({required GameState sanitizedState}) =>
      WireMessage(
        type: WireMessageType.startGame,
        payload: {'state': sanitizedState.toJson()},
      );

  static WireMessage stateSnapshot({required GameState sanitizedState}) =>
      WireMessage(
        type: WireMessageType.stateSnapshot,
        payload: {'state': sanitizedState.toJson()},
      );

  static WireMessage playCard({
    required String playerId,
    required int handIndex,
    required BoardPos targetPos,
  }) =>
      WireMessage(
        type: WireMessageType.gameAction,
        payload: {
          'kind': GameActionKind.playCard.name,
          'playerId': playerId,
          'handIndex': handIndex,
          'targetPos': targetPos.toJson(),
        },
      );

  static WireMessage discardDead({
    required String playerId,
    required int handIndex,
  }) =>
      WireMessage(
        type: WireMessageType.gameAction,
        payload: {
          'kind': GameActionKind.discardDead.name,
          'playerId': playerId,
          'handIndex': handIndex,
        },
      );

  static WireMessage passNoMoves({required String playerId}) => WireMessage(
        type: WireMessageType.gameAction,
        payload: {
          'kind': GameActionKind.passNoMoves.name,
          'playerId': playerId,
        },
      );

  static WireMessage error(String message) => WireMessage(
        type: WireMessageType.error,
        payload: {'message': message},
      );

  static WireMessage leave({required String playerId}) => WireMessage(
        type: WireMessageType.leave,
        payload: {'playerId': playerId},
      );
}
