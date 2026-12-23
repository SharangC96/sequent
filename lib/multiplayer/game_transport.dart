import 'dart:async';

import 'package:flutter/services.dart';

class BluetoothPeerDevice {
  const BluetoothPeerDevice({
    required this.name,
    required this.address,
    this.isPaired = false,
  });

  final String name;
  final String address;
  final bool isPaired;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BluetoothPeerDevice && address == other.address;

  @override
  int get hashCode => address.hashCode;
}

sealed class TransportEvent {
  const TransportEvent();
}

class DeviceFoundEvent extends TransportEvent {
  const DeviceFoundEvent(this.device);
  final BluetoothPeerDevice device;
}

class DiscoveryFinishedEvent extends TransportEvent {
  const DiscoveryFinishedEvent();
}

class ClientConnectedEvent extends TransportEvent {
  const ClientConnectedEvent({required this.clientId, required this.deviceName});
  final String clientId;
  final String deviceName;
}

class ClientDisconnectedEvent extends TransportEvent {
  const ClientDisconnectedEvent(this.clientId);
  final String clientId;
}

class ConnectedToHostEvent extends TransportEvent {
  const ConnectedToHostEvent(this.hostName);
  final String hostName;
}

class DisconnectedFromHostEvent extends TransportEvent {
  const DisconnectedFromHostEvent();
}

class MessageReceivedEvent extends TransportEvent {
  const MessageReceivedEvent({required this.senderId, required this.line});
  final String senderId;
  final String line;
}

class TransportErrorEvent extends TransportEvent {
  const TransportErrorEvent(this.message);
  final String message;
}

/// Abstract local offline transport layer.
///
/// Implemented by [BluetoothClassicTransport] on Android RFCOMM today;
/// Wi-Fi LAN or iOS MultipeerConnectivity can plug in cleanly later.
abstract class GameTransport {
  Stream<TransportEvent> get events;

  Future<bool> isSupported();
  Future<bool> isEnabled();
  Future<bool> requestPermissions();
  Future<bool> requestEnable();
  Future<bool> requestDiscoverable({int durationSeconds = 120});
  Future<List<BluetoothPeerDevice>> getPairedDevices();
  Future<void> startDiscovery();
  Future<void> stopDiscovery();
  Future<void> startHost();
  Future<void> stopHost();
  Future<void> connectToHost(String address);
  Future<void> disconnect();
  Future<void> sendToClient(String clientId, String line);
  Future<void> sendToHost(String line);
  void dispose();
}

/// Android Bluetooth Classic (RFCOMM) transport backed by Kotlin MethodChannel/EventChannel.
class BluetoothClassicTransport implements GameTransport {
  static const MethodChannel _method = MethodChannel('com.sequent/bluetooth');
  static const EventChannel _eventChannel =
      EventChannel('com.sequent/bluetooth_events');

  final StreamController<TransportEvent> _controller =
      StreamController<TransportEvent>.broadcast();
  StreamSubscription<dynamic>? _nativeSub;
  bool _initialized = false;

  void _ensureListening() {
    if (_initialized) return;
    _initialized = true;
    _nativeSub = _eventChannel.receiveBroadcastStream().listen(
      (dynamic raw) {
        if (raw is! Map) return;
        final map = Map<String, dynamic>.from(raw);
        final type = map['event'] as String? ?? '';
        switch (type) {
          case 'deviceFound':
            final address = map['address'] as String? ?? '';
            if (address.isEmpty) return;
            _controller.add(DeviceFoundEvent(BluetoothPeerDevice(
              name: (map['name'] as String?)?.trim().isNotEmpty == true
                  ? map['name'] as String
                  : 'Android Device',
              address: address,
              isPaired: map['paired'] as bool? ?? false,
            )));
          case 'discoveryFinished':
            _controller.add(const DiscoveryFinishedEvent());
          case 'clientConnected':
            _controller.add(ClientConnectedEvent(
              clientId: map['clientId'] as String? ?? '',
              deviceName: map['name'] as String? ?? 'Player',
            ));
          case 'clientDisconnected':
            _controller.add(
              ClientDisconnectedEvent(map['clientId'] as String? ?? ''),
            );
          case 'connectedToHost':
            _controller.add(
              ConnectedToHostEvent(map['name'] as String? ?? 'Host'),
            );
          case 'disconnectedFromHost':
            _controller.add(const DisconnectedFromHostEvent());
          case 'messageReceived':
            _controller.add(MessageReceivedEvent(
              senderId: map['senderId'] as String? ?? 'host',
              line: map['line'] as String? ?? '',
            ));
          case 'error':
            _controller.add(
              TransportErrorEvent(map['message'] as String? ?? 'Bluetooth error'),
            );
        }
      },
      onError: (Object err) {
        _controller.add(TransportErrorEvent(err.toString()));
      },
    );
  }

  @override
  Stream<TransportEvent> get events {
    _ensureListening();
    return _controller.stream;
  }

  Future<T?> _safeInvoke<T>(String methodName, [Map<String, dynamic>? args]) async {
    _ensureListening();
    try {
      return await _method.invokeMethod<T>(methodName, args);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      _controller.add(TransportErrorEvent(e.message ?? 'Platform error'));
      return null;
    }
  }

  @override
  Future<bool> isSupported() async =>
      (await _safeInvoke<bool>('isSupported')) ?? false;

  @override
  Future<bool> isEnabled() async =>
      (await _safeInvoke<bool>('isEnabled')) ?? false;

  @override
  Future<bool> requestPermissions() async =>
      (await _safeInvoke<bool>('requestPermissions')) ?? false;

  @override
  Future<bool> requestEnable() async =>
      (await _safeInvoke<bool>('requestEnable')) ?? false;

  @override
  Future<bool> requestDiscoverable({int durationSeconds = 120}) async =>
      (await _safeInvoke<bool>('requestDiscoverable', {'duration': durationSeconds})) ??
      false;

  @override
  Future<List<BluetoothPeerDevice>> getPairedDevices() async {
    final rawList = await _safeInvoke<List<dynamic>>('getPairedDevices');
    if (rawList == null) return const [];
    return rawList.whereType<Map>().map((item) {
      final map = Map<String, dynamic>.from(item);
      return BluetoothPeerDevice(
        name: (map['name'] as String?)?.trim().isNotEmpty == true
            ? map['name'] as String
            : 'Paired Device',
        address: map['address'] as String? ?? '',
        isPaired: true,
      );
    }).where((d) => d.address.isNotEmpty).toList();
  }

  @override
  Future<void> startDiscovery() async {
    await _safeInvoke<void>('startDiscovery');
  }

  @override
  Future<void> stopDiscovery() async {
    await _safeInvoke<void>('stopDiscovery');
  }

  @override
  Future<void> startHost() async {
    await _safeInvoke<void>('startHost');
  }

  @override
  Future<void> stopHost() async {
    await _safeInvoke<void>('stopHost');
  }

  @override
  Future<void> connectToHost(String address) async {
    await _safeInvoke<void>('connect', {'address': address});
  }

  @override
  Future<void> disconnect() async {
    await _safeInvoke<void>('disconnect');
  }

  @override
  Future<void> sendToClient(String clientId, String line) async {
    await _safeInvoke<void>('sendToClient', {'clientId': clientId, 'line': line});
  }

  @override
  Future<void> sendToHost(String line) async {
    await _safeInvoke<void>('sendToHost', {'line': line});
  }

  @override
  void dispose() {
    _nativeSub?.cancel();
    _controller.close();
  }
}
