import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../engine/game_engine.dart';
import '../models/board_layout.dart';
import '../models/card.dart';
import '../models/game_config.dart';
import '../models/game_state.dart';
import '../storage/local_preferences.dart';
import 'game_transport.dart';
import 'protocol.dart';

/// Coordinates game state across Pass & Play, Bluetooth Host, and Bluetooth Client modes.
class GameController extends ChangeNotifier {
  static const String _prefPlayerNameKey = 'player_name';

  GameController({
    GameEngine? engine,
    GameTransport? transport,
    DateTime Function()? clock,
    LocalPreferences? preferences,
  })  : _engine = engine ?? GameEngine(),
        _transport = transport ?? BluetoothClassicTransport(),
        _clock = clock ?? DateTime.now,
        _preferences = preferences ?? PlatformLocalPreferences() {
    _localPlayerId = 'p-${Random().nextInt(1 << 20).toRadixString(16)}';
    _transportSub = _transport.events.listen(_onTransportEvent);
    unawaited(_loadSavedPreferences());
  }

  final GameEngine _engine;
  final GameTransport _transport;
  final DateTime Function() _clock;
  final LocalPreferences _preferences;
  bool _localNameEditedByUser = false;
  DateTime? _turnStartedAt;
  StreamSubscription<TransportEvent>? _transportSub;

  Future<void> _loadSavedPreferences() async {
    final savedName = await _preferences.getString(_prefPlayerNameKey);
    if (savedName == null) return;
    final trimmed = savedName.trim();
    if (trimmed.isEmpty || _localNameEditedByUser) return;
    _localName = trimmed;
    notifyListeners();
  }

  int? _consumeTurnElapsedMs() {
    final started = _turnStartedAt;
    if (started == null) return null;
    final elapsed = _clock().difference(started).inMilliseconds;
    return elapsed < 0 ? 0 : elapsed;
  }

  void _syncTurnTimerAfterTransition() {
    final s = _state;
    if (s == null || s.isGameOver) {
      _turnStartedAt = null;
      return;
    }
    if (_mode == GameMode.passAndPlay && _privacyCurtainVisible) {
      // Pause timing while the phone is being passed between players.
      _turnStartedAt = null;
      return;
    }
    _turnStartedAt = _clock();
  }

  late final String _localPlayerId;
  String get localPlayerId => _localPlayerId;

  GameMode _mode = GameMode.passAndPlay;
  GameMode get mode => _mode;

  String _localName = 'Player 1';
  String get localName => _localName;

  int _teamCount = 2;
  int get teamCount => _teamCount;

  AssistSettings _assistDefaults = const AssistSettings();
  AssistSettings get assistDefaults => _assistDefaults;

  List<PlayerProfile> _lobbyPlayers = const [];
  List<PlayerProfile> get lobbyPlayers => _lobbyPlayers;

  /// Maps Bluetooth `clientId` -> `playerId` on host.
  final Map<String, String> _clientToPlayerId = {};

  final List<BluetoothPeerDevice> _discoveredDevices = [];
  List<BluetoothPeerDevice> get discoveredDevices =>
      List.unmodifiable(_discoveredDevices);

  bool _isScanning = false;
  bool get isScanning => _isScanning;

  bool _bluetoothReady = false;
  bool get bluetoothReady => _bluetoothReady;

  bool _isHosting = false;
  bool get isHosting => _isHosting;

  bool _isConnectedToHost = false;
  bool get isConnectedToHost => _isConnectedToHost;

  String? _statusMessage;
  String? get statusMessage => _statusMessage;

  String? _lastError;
  String? get lastError => _lastError;

  GameState? _state;
  GameState? get state => _state;

  int? _selectedHandIndex;
  int? get selectedHandIndex => _selectedHandIndex;

  /// In Pass & Play, hides the previous player's hand until the next player taps Ready.
  bool _privacyCurtainVisible = false;
  bool get privacyCurtainVisible => _privacyCurtainVisible;

  bool _privacyCurtainEnabled = true;
  bool get privacyCurtainEnabled => _privacyCurtainEnabled;

  bool get isMultiplayer => _mode != GameMode.passAndPlay;

  bool get isHost => _mode == GameMode.bluetoothHost;

  /// The player whose hand is shown on this device right now.
  String? get viewerPlayerId {
    final s = state;
    if (s == null) return null;
    if (_mode == GameMode.passAndPlay) {
      return s.currentPlayer.id;
    }
    return _localPlayerId;
  }

  /// The team of the player viewing this device (used so card outlines match
  /// your own team color even while waiting on an opponent's turn).
  TeamId? get viewerTeam {
    final s = state;
    final id = viewerPlayerId;
    if (s == null || id == null) return null;
    for (final p in s.config.players) {
      if (p.id == id) return p.team;
    }
    return s.currentPlayer.team;
  }

  /// True when the local user is allowed to act on the current turn.
  bool get canActNow {
    final s = state;
    if (s == null || s.isGameOver) return false;
    if (_mode == GameMode.passAndPlay) return !_privacyCurtainVisible;
    return s.currentPlayer.id == _localPlayerId;
  }

  List<PlayingCard> get viewerHand {
    final s = state;
    final id = viewerPlayerId;
    if (s == null || id == null) return const [];
    return s.hands[id] ?? const [];
  }

  AssistOverlay get currentAssistOverlay {
    final s = state;
    final id = viewerPlayerId;
    if (s == null || id == null) {
      return const AssistOverlay(
        handMatchingPositions: {},
        selectedValidPositions: {},
        deadCardIndices: {},
      );
    }
    if (_mode == GameMode.passAndPlay && _privacyCurtainVisible) {
      return const AssistOverlay(
        handMatchingPositions: {},
        selectedValidPositions: {},
        deadCardIndices: {},
      );
    }
    final overlay = _engine.computeAssistOverlay(
      s,
      id,
      selectedHandIndex: canActNow ? _selectedHandIndex : null,
    );
    return AssistOverlay(
      // Keep the viewer's own matching board spaces outlined even during an
      // opponent's turn (in multiplayer each device only holds its own hand).
      handMatchingPositions:
          s.config.assist.outlineHandCards && !s.isGameOver
              ? overlay.handMatchingPositions
              : const {},
      selectedValidPositions:
          canActNow ? overlay.selectedValidPositions : const {},
      deadCardIndices:
          s.config.assist.highlightDeadCards ? overlay.deadCardIndices : const {},
    );
  }

  // ---------------------------------------------------------------------------
  // Setup & configuration
  // ---------------------------------------------------------------------------

  bool get isGameSettingsLocked => _state != null && !_state!.isGameOver;

  void setLocalName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    _localNameEditedByUser = true;
    _localName = trimmed;
    unawaited(_preferences.setString(_prefPlayerNameKey, trimmed));
    notifyListeners();
  }

  void setTeamCount(int count) {
    if (isGameSettingsLocked) return;
    _teamCount = count == 3 ? 3 : 2;
    if (_lobbyPlayers.isNotEmpty) {
      _lobbyPlayers = GameConfig.assignBalancedTeams(_lobbyPlayers, _teamCount);
      if (_isHosting) _broadcastLobbyState();
    }
    notifyListeners();
  }

  void updateAssistDefaults(AssistSettings settings) {
    if (isGameSettingsLocked) {
      _lastError = 'Game settings cannot be changed during an active match.';
      notifyListeners();
      return;
    }
    _assistDefaults = settings;
    if (_isHosting) _broadcastLobbyState();
    notifyListeners();
  }

  void setPrivacyCurtainEnabled(bool enabled) {
    _privacyCurtainEnabled = enabled;
    if (!enabled) {
      final wasHidden = _privacyCurtainVisible;
      _privacyCurtainVisible = false;
      if (wasHidden && _state != null && !_state!.isGameOver) {
        _turnStartedAt = _clock();
      }
    }
    notifyListeners();
  }

  void revealPassAndPlayHand() {
    _privacyCurtainVisible = false;
    if (_state != null && !_state!.isGameOver && _turnStartedAt == null) {
      _turnStartedAt = _clock();
    }
    notifyListeners();
  }

  void clearError() {
    _lastError = null;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Pass & Play setup
  // ---------------------------------------------------------------------------

  void preparePassAndPlay({int playerCount = 2}) {
    _mode = GameMode.passAndPlay;
    _isHosting = false;
    _isConnectedToHost = false;
    _statusMessage = null;
    _lastError = null;
    setPassAndPlayPlayerCount(playerCount);
  }

  void setPassAndPlayPlayerCount(int count) {
    final clamped = count.clamp(2, 12);
    final raw = List.generate(clamped, (i) {
      final existing = i < _lobbyPlayers.length ? _lobbyPlayers[i] : null;
      final defaultName = i == 0 ? _localName : 'Player ${i + 1}';
      final useName = (existing == null ||
              (i == 0 && existing.name == 'Player 1' && _localName != 'Player 1'))
          ? defaultName
          : existing.name;
      return PlayerProfile(
        id: 'local-$i',
        name: useName,
        team: TeamId.emerald,
        isHost: i == 0,
      );
    });
    _lobbyPlayers = GameConfig.assignBalancedTeams(raw, _teamCount);
    notifyListeners();
  }

  void renameLobbyPlayer(int index, String name) {
    if (index < 0 || index >= _lobbyPlayers.length) return;
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final list = List<PlayerProfile>.from(_lobbyPlayers);
    list[index] = list[index].copyWith(name: trimmed);
    _lobbyPlayers = list;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Bluetooth Classic Host / Join
  // ---------------------------------------------------------------------------

  Future<bool> _ensureBluetoothReady() async {
    final supported = await _transport.isSupported();
    if (!supported) {
      _bluetoothReady = false;
      _lastError =
          'Bluetooth Classic is not available on this device. You can still use Pass & Play!';
      notifyListeners();
      return false;
    }
    final permitted = await _transport.requestPermissions();
    if (!permitted) {
      _bluetoothReady = false;
      _lastError = 'Bluetooth permission is required for local multiplayer.';
      notifyListeners();
      return false;
    }
    final enabled = await _transport.isEnabled();
    if (!enabled) {
      final turnedOn = await _transport.requestEnable();
      if (!turnedOn) {
        _bluetoothReady = false;
        _lastError = 'Turn on Bluetooth to host or join a local game.';
        notifyListeners();
        return false;
      }
    }
    _bluetoothReady = true;
    _lastError = null;
    notifyListeners();
    return true;
  }

  Future<void> startBluetoothHost({required String hostName}) async {
    _mode = GameMode.bluetoothHost;
    _localName = hostName.trim().isEmpty ? 'Host' : hostName.trim();
    _clientToPlayerId.clear();
    _lobbyPlayers = [
      PlayerProfile(
        id: _localPlayerId,
        name: _localName,
        team: TeamId.emerald,
        isHost: true,
      ),
    ];
    _statusMessage = 'Preparing Bluetooth host...';
    notifyListeners();

    if (!await _ensureBluetoothReady()) {
      _statusMessage = null;
      notifyListeners();
      return;
    }

    await _transport.requestDiscoverable(durationSeconds: 180);
    await _transport.startHost();
    _isHosting = true;
    _statusMessage = 'Waiting for friends to connect via Bluetooth...';
    notifyListeners();
  }

  Future<void> prepareBluetoothJoin({required String playerName}) async {
    _mode = GameMode.bluetoothClient;
    _localName = playerName.trim().isEmpty ? 'Player' : playerName.trim();
    _isHosting = false;
    _isConnectedToHost = false;
    _discoveredDevices.clear();
    _statusMessage = 'Checking Bluetooth...';
    notifyListeners();

    if (!await _ensureBluetoothReady()) {
      _statusMessage = null;
      notifyListeners();
      return;
    }

    final paired = await _transport.getPairedDevices();
    for (final d in paired) {
      if (!_discoveredDevices.contains(d)) _discoveredDevices.add(d);
    }
    _statusMessage = 'Select your host device or scan for nearby phones.';
    notifyListeners();
  }

  Future<void> scanForDevices() async {
    if (!await _ensureBluetoothReady()) return;
    _isScanning = true;
    _statusMessage = 'Scanning for nearby Bluetooth devices...';
    notifyListeners();
    await _transport.startDiscovery();
  }

  Future<void> stopScan() async {
    _isScanning = false;
    await _transport.stopDiscovery();
    notifyListeners();
  }

  Future<void> connectToHostDevice(BluetoothPeerDevice device) async {
    await stopScan();
    _statusMessage = 'Connecting to ${device.name}...';
    _lastError = null;
    notifyListeners();
    await _transport.connectToHost(device.address);
  }

  Future<void> leaveSession() async {
    if (_isHosting) {
      await _transport.stopHost();
    } else if (_isConnectedToHost) {
      await _transport.sendToHost(
        WireMessage.leave(playerId: _localPlayerId).encodeLine(),
      );
      await _transport.disconnect();
    }
    await _transport.stopDiscovery();
    _isHosting = false;
    _isConnectedToHost = false;
    _isScanning = false;
    _clientToPlayerId.clear();
    _state = null;
    _selectedHandIndex = null;
    _privacyCurtainVisible = false;
    _turnStartedAt = null;
    _statusMessage = null;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Game lifecycle & actions
  // ---------------------------------------------------------------------------

  bool startGame() {
    if (_lobbyPlayers.length < 2) {
      _lastError = 'Need at least 2 players to start.';
      notifyListeners();
      return false;
    }
    if (_mode == GameMode.bluetoothClient) {
      _lastError = 'Only the host can start the game.';
      notifyListeners();
      return false;
    }

    final balanced = GameConfig.assignBalancedTeams(_lobbyPlayers, _teamCount);
    _lobbyPlayers = balanced;
    final config = GameConfig(
      players: balanced,
      teamCount: _teamCount,
      assist: _assistDefaults,
    );
    _state = _engine.newGame(config);
    _selectedHandIndex = null;
    _lastError = null;
    _privacyCurtainVisible =
        _mode == GameMode.passAndPlay && _privacyCurtainEnabled;
    _syncTurnTimerAfterTransition();

    if (isHost) {
      _broadcastGameState(isStart: true);
    }
    notifyListeners();
    return true;
  }

  void selectHandCard(int index) {
    if (!canActNow) return;
    _selectedHandIndex = _selectedHandIndex == index ? null : index;
    _lastError = null;
    notifyListeners();
  }

  bool _hasChosenDirectTapMode = false;
  bool get hasChosenDirectTapMode => _hasChosenDirectTapMode;

  bool _confirmDirectPlacement = false;
  bool get confirmDirectPlacement => _confirmDirectPlacement;

  void setDirectTapPreference({required bool confirmEachTime}) {
    _hasChosenDirectTapMode = true;
    _confirmDirectPlacement = confirmEachTime;
    notifyListeners();
  }

  /// Resolves which hand card index should be used when tapping [pos] on the board.
  ///
  /// If a card is already selected in hand and valid for [pos], returns it.
  /// Otherwise checks if the player holds a matching normal card for an open space
  /// (so players can tap straight on the board without selecting from hand first).
  int? resolveDirectTapCardIndex(BoardPos pos) {
    final s = _state;
    final playerId = viewerPlayerId;
    if (s == null || playerId == null || !canActNow) return null;

    final hand = s.hands[playerId] ?? const [];
    final player = s.currentPlayer;
    final selected = _selectedHandIndex;

    // 1. Selected card is valid for this cell — use it directly.
    if (selected != null && selected >= 0 && selected < hand.length) {
      final selectedCard = hand[selected];
      final valid = _engine.validTargetsForCard(s, selectedCard, player.team);
      if (valid.contains(pos)) return selected;
    }

    // 2. Direct tap on an open matching board card in hand.
    if (s.ownerAt(pos) == null && !BoardLayout.isCorner(pos.row, pos.col)) {
      final boardCard = BoardLayout.cardAt(pos);
      if (boardCard != null) {
        final matchIndex = hand.indexWhere((c) => c == boardCard);
        if (matchIndex != -1) return matchIndex;
      }
    }

    // 3. Preserve specific error feedback if a card (e.g. blocked wild Jack) was selected.
    if (selected != null && selected >= 0 && selected < hand.length) {
      return selected;
    }

    // No card selected and no direct match — give gentle guidance.
    final boardCard = BoardLayout.cardAt(pos);
    if (s.ownerAt(pos) != null) {
      _lastError = 'Space is occupied — select a One-Eyed Jack to remove.';
    } else if (boardCard != null) {
      _lastError =
          'You don\'t have ${boardCard.display} in hand. Tap a glowing space or select a Wild Jack.';
    }
    notifyListeners();
    return null;
  }

  void playCardAt(int handIndex, BoardPos pos) {
    final s = _state;
    final playerId = viewerPlayerId;
    if (s == null || playerId == null || !canActNow) return;

    if (_mode == GameMode.bluetoothClient) {
      _transport.sendToHost(
        WireMessage.playCard(
          playerId: playerId,
          handIndex: handIndex,
          targetPos: pos,
        ).encodeLine(),
      );
      _selectedHandIndex = null;
      notifyListeners();
      return;
    }

    _applyPlayCardAuthoritative(
      playerId: playerId,
      handIndex: handIndex,
      targetPos: pos,
    );
  }

  void tapBoardCell(BoardPos pos) {
    final idx = resolveDirectTapCardIndex(pos);
    if (idx == null) return;
    playCardAt(idx, pos);
  }

  void discardSelectedDeadCard() {
    final idx = _selectedHandIndex;
    final playerId = viewerPlayerId;
    if (_state == null || idx == null || playerId == null || !canActNow) return;

    if (_mode == GameMode.bluetoothClient) {
      _transport.sendToHost(
        WireMessage.discardDead(
          playerId: playerId,
          handIndex: idx,
        ).encodeLine(),
      );
      _selectedHandIndex = null;
      notifyListeners();
      return;
    }

    _applyDiscardDeadAuthoritative(playerId: playerId, handIndex: idx);
  }

  void passTurnIfStuck() {
    final playerId = viewerPlayerId;
    if (_state == null || playerId == null || !canActNow) return;

    if (_mode == GameMode.bluetoothClient) {
      _transport.sendToHost(
        WireMessage.passNoMoves(playerId: playerId).encodeLine(),
      );
      return;
    }

    final res = _engine.passTurnIfStuck(
      _state!,
      playerId: playerId,
      turnElapsedMs: _consumeTurnElapsedMs(),
    );
    if (!res.isOk) {
      _lastError = res.error;
    } else {
      _state = res.state;
      _selectedHandIndex = null;
      _lastError = null;
      if (_mode == GameMode.passAndPlay &&
          _privacyCurtainEnabled &&
          !_state!.isGameOver) {
        _privacyCurtainVisible = true;
      }
      _syncTurnTimerAfterTransition();
      if (isHost) _broadcastGameState();
    }
    notifyListeners();
  }

  bool get canCurrentViewerPassStuck {
    final s = _state;
    final id = viewerPlayerId;
    if (s == null || id == null || !canActNow) return false;
    final hand = s.hands[id] ?? const [];
    final hasDead = hand.any((c) => _engine.isCardDead(s, c));
    if (hasDead &&
        (!s.deadDiscardUsedThisTurn ||
            s.config.assist.allowUnlimitedDeadDiscards)) {
      return false;
    }
    return !_engine.hasAnyPlayableMove(s, id);
  }

  bool isHandCardDead(int index) {
    final s = _state;
    final hand = viewerHand;
    if (s == null || index < 0 || index >= hand.length) return false;
    return _engine.isCardDead(s, hand[index]);
  }

  void _applyPlayCardAuthoritative({
    required String playerId,
    required int handIndex,
    required BoardPos targetPos,
    String? originClientId,
  }) {
    final s = _state;
    if (s == null) return;
    final res = _engine.playCard(
      s,
      playerId: playerId,
      handIndex: handIndex,
      targetPos: targetPos,
      turnElapsedMs: _consumeTurnElapsedMs(),
    );
    if (!res.isOk) {
      if (originClientId != null) {
        _transport.sendToClient(
          originClientId,
          WireMessage.error(res.error!).encodeLine(),
        );
      } else {
        _lastError = res.error;
      }
      notifyListeners();
      return;
    }

    _state = res.state;
    _selectedHandIndex = null;
    _lastError = null;
    if (_mode == GameMode.passAndPlay &&
        _privacyCurtainEnabled &&
        !_state!.isGameOver) {
      _privacyCurtainVisible = true;
    }
    _syncTurnTimerAfterTransition();
    if (isHost) _broadcastGameState();
    notifyListeners();
  }

  void _applyDiscardDeadAuthoritative({
    required String playerId,
    required int handIndex,
    String? originClientId,
  }) {
    final s = _state;
    if (s == null) return;
    final res = _engine.discardDeadCard(
      s,
      playerId: playerId,
      handIndex: handIndex,
    );
    if (!res.isOk) {
      if (originClientId != null) {
        _transport.sendToClient(
          originClientId,
          WireMessage.error(res.error!).encodeLine(),
        );
      } else {
        _lastError = res.error;
      }
      notifyListeners();
      return;
    }

    _state = res.state;
    _selectedHandIndex = null;
    _lastError = null;
    if (isHost) _broadcastGameState();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Host broadcasts & transport event handling
  // ---------------------------------------------------------------------------

  void _broadcastLobbyState() {
    final msg = WireMessage.lobbyState(
      players: _lobbyPlayers,
      teamCount: _teamCount,
      assist: _assistDefaults,
    ).encodeLine();
    for (final clientId in _clientToPlayerId.keys) {
      _transport.sendToClient(clientId, msg);
    }
  }

  void _broadcastGameState({bool isStart = false}) {
    final s = _state;
    if (s == null) return;
    for (final entry in _clientToPlayerId.entries) {
      final sanitized = s.sanitizeForPlayer(entry.value);
      final msg = isStart
          ? WireMessage.startGame(sanitizedState: sanitized)
          : WireMessage.stateSnapshot(sanitizedState: sanitized);
      _transport.sendToClient(entry.key, msg.encodeLine());
    }
  }

  void _onTransportEvent(TransportEvent event) {
    switch (event) {
      case DeviceFoundEvent(:final device):
        if (!_discoveredDevices.contains(device)) {
          _discoveredDevices.add(device);
          notifyListeners();
        }
      case DiscoveryFinishedEvent():
        _isScanning = false;
        _statusMessage = _discoveredDevices.isEmpty
            ? 'No nearby devices found. Pair phones in Android Settings and try again.'
            : 'Tap your host device to connect.';
        notifyListeners();
      case ClientConnectedEvent(:final clientId, :final deviceName):
        _statusMessage = '$deviceName connected. Waiting for player info...';
        _clientToPlayerId.putIfAbsent(clientId, () => 'bt-$clientId');
        notifyListeners();
      case ClientDisconnectedEvent(:final clientId):
        final pid = _clientToPlayerId.remove(clientId);
        if (pid != null && _state == null) {
          _lobbyPlayers = _lobbyPlayers.where((p) => p.id != pid).toList();
          _lobbyPlayers = GameConfig.assignBalancedTeams(_lobbyPlayers, _teamCount);
          _broadcastLobbyState();
        }
        _statusMessage = 'A player disconnected.';
        notifyListeners();
      case ConnectedToHostEvent(:final hostName):
        _isConnectedToHost = true;
        _statusMessage = 'Connected to $hostName!';
        _lastError = null;
        _transport.sendToHost(
          WireMessage.hello(playerId: _localPlayerId, name: _localName).encodeLine(),
        );
        notifyListeners();
      case DisconnectedFromHostEvent():
        _isConnectedToHost = false;
        _statusMessage = 'Disconnected from host.';
        notifyListeners();
      case MessageReceivedEvent(:final senderId, :final line):
        _handleWireLine(senderId, line);
      case TransportErrorEvent(:final message):
        _lastError = message;
        notifyListeners();
    }
  }

  void _handleWireLine(String senderId, String line) {
    final msg = WireMessage.tryDecodeLine(line);
    if (msg == null) return;

    if (isHost) {
      switch (msg.type) {
        case WireMessageType.hello:
          final playerId = msg.payload['playerId'] as String? ?? 'bt-$senderId';
          final name = msg.payload['name'] as String? ?? 'Player';
          _clientToPlayerId[senderId] = playerId;
          final existing = _lobbyPlayers.any((p) => p.id == playerId);
          if (!existing && _lobbyPlayers.length < 12) {
            _lobbyPlayers = GameConfig.assignBalancedTeams(
              [
                ..._lobbyPlayers,
                PlayerProfile(
                  id: playerId,
                  name: name,
                  team: TeamId.emerald,
                ),
              ],
              _teamCount,
            );
          }
          _statusMessage = '$name joined the lobby.';
          _broadcastLobbyState();
          notifyListeners();
        case WireMessageType.gameAction:
          final kindName = msg.payload['kind'] as String?;
          final playerId = _clientToPlayerId[senderId] ??
              (msg.payload['playerId'] as String? ?? '');
          if (kindName == GameActionKind.playCard.name) {
            _applyPlayCardAuthoritative(
              playerId: playerId,
              handIndex: msg.payload['handIndex'] as int,
              targetPos: BoardPos.fromJson(
                msg.payload['targetPos'] as Map<String, dynamic>,
              ),
              originClientId: senderId,
            );
          } else if (kindName == GameActionKind.discardDead.name) {
            _applyDiscardDeadAuthoritative(
              playerId: playerId,
              handIndex: msg.payload['handIndex'] as int,
              originClientId: senderId,
            );
          } else if (kindName == GameActionKind.passNoMoves.name &&
              _state != null) {
            final res = _engine.passTurnIfStuck(
              _state!,
              playerId: playerId,
              turnElapsedMs: _consumeTurnElapsedMs(),
            );
            if (res.isOk) {
              _state = res.state;
              _syncTurnTimerAfterTransition();
              _broadcastGameState();
            } else {
              _transport.sendToClient(
                senderId,
                WireMessage.error(res.error!).encodeLine(),
              );
            }
            notifyListeners();
          }
        case WireMessageType.leave:
          final pid = _clientToPlayerId.remove(senderId);
          if (pid != null && _state == null) {
            _lobbyPlayers = _lobbyPlayers.where((p) => p.id != pid).toList();
            _lobbyPlayers =
                GameConfig.assignBalancedTeams(_lobbyPlayers, _teamCount);
            _broadcastLobbyState();
            notifyListeners();
          }
        default:
          break;
      }
      return;
    }

    // Client handling
    switch (msg.type) {
      case WireMessageType.lobbyState:
        _lobbyPlayers = (msg.payload['players'] as List<dynamic>)
            .map((p) => PlayerProfile.fromJson(p as Map<String, dynamic>))
            .toList();
        _teamCount = msg.payload['teamCount'] as int? ?? 2;
        _assistDefaults = AssistSettings.fromJson(
          (msg.payload['assist'] as Map<String, dynamic>?) ?? const {},
        );
        notifyListeners();
      case WireMessageType.startGame:
      case WireMessageType.stateSnapshot:
        _state = GameState.fromJson(
          msg.payload['state'] as Map<String, dynamic>,
        );
        _selectedHandIndex = null;
        _lastError = null;
        notifyListeners();
      case WireMessageType.error:
        _lastError = msg.payload['message'] as String? ?? 'Action rejected.';
        notifyListeners();
      default:
        break;
    }
  }

  @override
  void dispose() {
    _transportSub?.cancel();
    _transport.dispose();
    super.dispose();
  }
}
