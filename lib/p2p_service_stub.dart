typedef P2PRawEventHandler = void Function(String rawEventJson);

class _LoopbackRoom {
  P2PRawEventHandler? hostCallback;
  P2PRawEventHandler? guestCallback;
}

final Map<String, _LoopbackRoom> _loopbackRooms = <String, _LoopbackRoom>{};
String _simulatedInitialRoomCode = '';
String? _activeRoomCode;
bool _activeIsHost = false;
P2PRawEventHandler? _currentCallback;

void setEventCallback(P2PRawEventHandler callback) {
  _currentCallback = callback;
}

void setRoomVariant(String variantName) {}

void hostRoom(String code) {
  disconnect();
  _activeRoomCode = code;
  _activeIsHost = true;
  final room = _loopbackRooms.putIfAbsent(code, () => _LoopbackRoom());
  room.hostCallback = _currentCallback;
  _currentCallback?.call(
    '{"type":"waiting","payload":{"roomCode":"$code","transport":"loopback"}}',
  );
}

void joinRoom(String code) {
  disconnect();
  _activeRoomCode = code;
  _activeIsHost = false;
  final room = _loopbackRooms[code];
  if (room == null || room.hostCallback == null) {
    _currentCallback?.call(
      '{"type":"error","payload":{"message":"Room $code not found"}}',
    );
    return;
  }
  room.guestCallback = _currentCallback;
  room.hostCallback?.call(
    '{"type":"connected","payload":{"roomCode":"$code","transport":"loopback"}}',
  );
  _currentCallback?.call(
    '{"type":"connected","payload":{"roomCode":"$code","transport":"loopback"}}',
  );
}

void sendPayload(String rawJson) {
  final code = _activeRoomCode;
  if (code == null) return;
  final room = _loopbackRooms[code];
  if (room == null) return;

  final escaped = rawJson
      .replaceAll(r'\', r'\\')
      .replaceAll('"', r'\"');
  final eventJson = '{"type":"data","payload":{"raw":"$escaped"}}';

  if (_activeIsHost) {
    room.guestCallback?.call(eventJson);
  } else {
    room.hostCallback?.call(eventJson);
  }
}

void disconnect() {
  final code = _activeRoomCode;
  if (code != null) {
    final room = _loopbackRooms[code];
    if (room != null) {
      if (_activeIsHost) {
        room.hostCallback = null;
        room.guestCallback?.call('{"type":"peer_left","payload":{}}');
      } else {
        room.guestCallback = null;
        room.hostCallback?.call('{"type":"peer_left","payload":{}}');
      }
      if (room.hostCallback == null && room.guestCallback == null) {
        _loopbackRooms.remove(code);
      }
    }
  }
  _activeRoomCode = null;
}

String getInitialRoomFromUrl() => _simulatedInitialRoomCode;

void setSimulatedInitialRoomForTest(String code) {
  _simulatedInitialRoomCode = code;
}

String buildInviteUrl(String code) => 'https://oxo.vercel.app/?room=$code';

void clearRoomFromUrl() {
  _simulatedInitialRoomCode = '';
}

void simulateIncomingPeerConnectionForTest(String code) {
  final room = _loopbackRooms[code];
  room?.hostCallback?.call(
    '{"type":"connected","payload":{"roomCode":"$code","transport":"loopback"}}',
  );
}

void simulateIncomingDataForTest(String rawJson) {
  final escaped = rawJson
      .replaceAll(r'\', r'\\')
      .replaceAll('"', r'\"');
  _currentCallback?.call('{"type":"data","payload":{"raw":"$escaped"}}');
}

void simulatePeerLeftForTest() {
  _currentCallback?.call('{"type":"peer_left","payload":{}}');
}

void resetLoopbackForTest() {
  _loopbackRooms.clear();
  _activeRoomCode = null;
  _simulatedInitialRoomCode = '';
}
