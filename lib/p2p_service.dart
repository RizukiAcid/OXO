import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'p2p_service_stub.dart'
    if (dart.library.js_interop) 'p2p_service_web.dart' as platform_p2p;

enum P2PConnectionStatus {
  disconnected,
  waitingForPeer,
  connecting,
  connected,
  peerLeft,
  error,
}

class P2PMessage {
  final String type;
  final Map<String, dynamic> data;

  const P2PMessage({
    required this.type,
    required this.data,
  });
}

class P2PService {
  P2PService._() {
    platform_p2p.setEventCallback(_handlePlatformEvent);
  }

  static final P2PService instance = P2PService._();

  static const String _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  P2PConnectionStatus status = P2PConnectionStatus.disconnected;
  String? roomCode;
  bool isHost = false;
  String? errorMessage;

  final StreamController<P2PMessage> _messageController =
      StreamController<P2PMessage>.broadcast();
  final StreamController<P2PConnectionStatus> _statusController =
      StreamController<P2PConnectionStatus>.broadcast();

  Stream<P2PMessage> get messages => _messageController.stream;
  Stream<P2PConnectionStatus> get statusStream => _statusController.stream;

  static String generateRoomCode({int length = 6}) {
    final rand = Random();
    final buffer = StringBuffer();
    for (int i = 0; i < length; i++) {
      buffer.write(_alphabet[rand.nextInt(_alphabet.length)]);
    }
    return buffer.toString();
  }

  static String normalizeRoomCode(String input) {
    return input.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  }

  String createRoom({String? customCode, String variantName = 'classic'}) {
    platform_p2p.setEventCallback(_handlePlatformEvent);
    final code = (customCode != null && customCode.length == 6)
        ? customCode.toUpperCase()
        : generateRoomCode();
    roomCode = code;
    isHost = true;
    errorMessage = null;
    platform_p2p.setRoomVariant(variantName);
    _updateStatus(P2PConnectionStatus.waitingForPeer);
    platform_p2p.hostRoom(code);
    return code;
  }

  void setRoomVariant(String variantName) {
    platform_p2p.setRoomVariant(variantName);
  }

  void joinRoom(String code) {
    platform_p2p.setEventCallback(_handlePlatformEvent);
    final cleaned = normalizeRoomCode(code);
    if (cleaned.length != 6) {
      errorMessage = 'Enter a valid 6-character room key';
      _updateStatus(P2PConnectionStatus.error);
      return;
    }
    roomCode = cleaned;
    isHost = false;
    errorMessage = null;
    _updateStatus(P2PConnectionStatus.connecting);
    platform_p2p.joinRoom(cleaned);
  }

  void send(String type, Map<String, dynamic> data) {
    final payload = jsonEncode(<String, dynamic>{
      'type': type,
      'data': data,
    });
    platform_p2p.sendPayload(payload);
  }

  void disconnect() {
    platform_p2p.disconnect();
    roomCode = null;
    isHost = false;
    errorMessage = null;
    _updateStatus(P2PConnectionStatus.disconnected);
  }

  String getInitialRoomFromUrl() => platform_p2p.getInitialRoomFromUrl();

  String buildInviteUrl(String code) => platform_p2p.buildInviteUrl(code);

  void clearRoomFromUrl() => platform_p2p.clearRoomFromUrl();

  void _updateStatus(P2PConnectionStatus nextStatus) {
    status = nextStatus;
    _statusController.add(nextStatus);
  }

  void _handlePlatformEvent(String rawEventJson) {
    try {
      final decoded = jsonDecode(rawEventJson);
      if (decoded is! Map<String, dynamic>) return;
      final eventType = decoded['type'] as String? ?? '';
      final payload =
          (decoded['payload'] as Map<String, dynamic>?) ?? <String, dynamic>{};

      switch (eventType) {
        case 'waiting':
          _updateStatus(P2PConnectionStatus.waitingForPeer);
          break;
        case 'connected':
          _updateStatus(P2PConnectionStatus.connected);
          break;
        case 'peer_left':
          _updateStatus(P2PConnectionStatus.peerLeft);
          break;
        case 'error':
          errorMessage = payload['message'] as String? ?? 'Connection failed';
          _updateStatus(P2PConnectionStatus.error);
          break;
        case 'data':
          final raw = payload['raw'] as String?;
          if (raw != null && raw.isNotEmpty) {
            final msgMap = jsonDecode(raw);
            if (msgMap is Map<String, dynamic>) {
              final msgType = msgMap['type'] as String? ?? '';
              final msgData = (msgMap['data'] as Map<String, dynamic>?) ??
                  <String, dynamic>{};
              _messageController.add(P2PMessage(type: msgType, data: msgData));
            }
          }
          break;
      }
    } catch (_) {}
  }

  // Test helpers
  void simulatePeerConnectedForTest() {
    if (roomCode != null) {
      platform_p2p.simulateIncomingPeerConnectionForTest(roomCode!);
    }
  }

  void simulateIncomingMessageForTest(String type, Map<String, dynamic> data) {
    final encoded = jsonEncode(<String, dynamic>{
      'type': type,
      'data': data,
    });
    platform_p2p.simulateIncomingDataForTest(encoded);
  }

  void simulatePeerLeftForTest() {
    platform_p2p.simulatePeerLeftForTest();
  }

  void resetForTest() {
    disconnect();
    platform_p2p.resetLoopbackForTest();
  }
}
