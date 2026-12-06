import 'dart:convert';

typedef P2PRawEventHandler = void Function(String rawEventJson);

class _LoopbackRoom {
  String roomCode;
  String status;
  String variant;
  int updatedAt;
  bool isStale;
  bool isSeededRemote;
  P2PRawEventHandler? hostCallback;
  P2PRawEventHandler? guestCallback;

  _LoopbackRoom({
    required this.roomCode,
    this.status = 'waiting',
    this.variant = 'classic',
    required this.updatedAt,
    this.isStale = false,
    this.isSeededRemote = false,
  });
}

final Map<String, _LoopbackRoom> _loopbackRooms = <String, _LoopbackRoom>{};
String _simulatedInitialRoomCode = '';
String? _activeRoomCode;
bool _activeIsHost = false;
String _currentVariant = 'classic';
P2PRawEventHandler? _currentCallback;

void setEventCallback(P2PRawEventHandler callback) {
  _currentCallback = callback;
}

void setRoomVariant(String variantName) {
  _currentVariant = variantName;
  if (_activeIsHost && _activeRoomCode != null) {
    final room = _loopbackRooms[_activeRoomCode!];
    if (room != null) {
      room.variant = variantName;
      room.updatedAt = DateTime.now().millisecondsSinceEpoch;
    }
  }
}

void fetchRooms(String requestId) {
  final list = <Map<String, dynamic>>[];
  for (final room in _loopbackRooms.values) {
    if (room.status == 'connected' && !room.isStale) {
      continue;
    }
    list.add(<String, dynamic>{
      'roomCode': room.roomCode,
      'status': room.status,
      'variant': room.variant,
      'updatedAt': room.updatedAt,
      'isStale': room.isStale,
    });
  }

  list.sort((a, b) {
    final aJoinable =
        (a['status'] == 'waiting' && a['isStale'] != true) ? 1 : 0;
    final bJoinable =
        (b['status'] == 'waiting' && b['isStale'] != true) ? 1 : 0;
    if (aJoinable != bJoinable) return bJoinable - aJoinable;
    return (b['updatedAt'] as int).compareTo(a['updatedAt'] as int);
  });

  final encoded = jsonEncode(<String, dynamic>{
    'type': 'rooms_list',
    'payload': <String, dynamic>{
      'requestId': requestId,
      'rooms': list,
    },
  });
  _currentCallback?.call(encoded);
}

void deleteRoom(String code, String requestId) {
  final normalized = code.trim().toUpperCase();
  final existing = _loopbackRooms[normalized];
  if (existing != null && existing.status == 'connected' && !existing.isStale) {
    final errJson = jsonEncode(<String, dynamic>{
      'type': 'room_deleted',
      'payload': <String, dynamic>{
        'requestId': requestId,
        'roomCode': normalized,
        'ok': false,
        'message':
            'Room $normalized is in an active match and cannot be deleted.',
      },
    });
    _currentCallback?.call(errJson);
    return;
  }

  if (_activeRoomCode == normalized) {
    _activeRoomCode = null;
    _activeIsHost = false;
  }
  _loopbackRooms.remove(normalized);

  final okJson = jsonEncode(<String, dynamic>{
    'type': 'room_deleted',
    'payload': <String, dynamic>{
      'requestId': requestId,
      'roomCode': normalized,
      'ok': true,
    },
  });
  _currentCallback?.call(okJson);
}

void hostRoom(String code) {
  disconnect();
  _activeRoomCode = code;
  _activeIsHost = true;
  final now = DateTime.now().millisecondsSinceEpoch;
  final room = _loopbackRooms.putIfAbsent(
    code,
    () => _LoopbackRoom(
      roomCode: code,
      status: 'waiting',
      variant: _currentVariant,
      updatedAt: now,
    ),
  );
  room.status = 'waiting';
  room.variant = _currentVariant;
  room.updatedAt = now;
  room.isStale = false;
  room.isSeededRemote = false;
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
  if (room == null) {
    _currentCallback?.call(
      '{"type":"error","payload":{"message":"Room $code not found"}}',
    );
    return;
  }
  if (room.status == 'closed') {
    _currentCallback?.call(
      '{"type":"error","payload":{"message":"Room $code is closed or has been deleted."}}',
    );
    return;
  }
  if (room.status == 'connected') {
    _currentCallback?.call(
      '{"type":"error","payload":{"message":"Room $code already has an active match."}}',
    );
    return;
  }
  if (room.hostCallback == null && !room.isSeededRemote) {
    _currentCallback?.call(
      '{"type":"error","payload":{"message":"Room $code not found"}}',
    );
    return;
  }

  room.status = 'connected';
  room.updatedAt = DateTime.now().millisecondsSinceEpoch;
  room.guestCallback = _currentCallback;
  room.hostCallback?.call(
    '{"type":"connected","payload":{"roomCode":"$code","transport":"loopback"}}',
  );
  _currentCallback?.call(
    '{"type":"connected","payload":{"roomCode":"$code","transport":"loopback"}}',
  );

  if (room.isSeededRemote && room.hostCallback == null) {
    final initRaw = jsonEncode(<String, dynamic>{
      'type': 'match_init',
      'data': <String, dynamic>{
        'variant': room.variant,
        'roomCode': code,
      },
    });
    final eventJson = jsonEncode(<String, dynamic>{
      'type': 'data',
      'payload': <String, dynamic>{'raw': initRaw},
    });
    _currentCallback?.call(eventJson);
  }
}

void sendPayload(String rawJson) {
  final code = _activeRoomCode;
  if (code == null) return;
  final room = _loopbackRooms[code];
  if (room == null) return;

  final escaped = rawJson.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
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
      room.status = 'closed';
      room.updatedAt = DateTime.now().millisecondsSinceEpoch;
      if (_activeIsHost) {
        room.hostCallback = null;
        room.guestCallback?.call('{"type":"peer_left","payload":{}}');
      } else {
        room.guestCallback = null;
        room.hostCallback?.call('{"type":"peer_left","payload":{}}');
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

void seedRoomForTest({
  required String roomCode,
  String status = 'waiting',
  String variant = 'classic',
  int? updatedAt,
  bool isStale = false,
}) {
  final normalized = roomCode.trim().toUpperCase();
  _loopbackRooms[normalized] = _LoopbackRoom(
    roomCode: normalized,
    status: status,
    variant: variant,
    updatedAt: updatedAt ?? DateTime.now().millisecondsSinceEpoch,
    isStale: isStale,
    isSeededRemote: status == 'waiting',
  );
}

void simulateIncomingPeerConnectionForTest(String code) {
  final room = _loopbackRooms[code];
  if (room != null) {
    room.status = 'connected';
  }
  room?.hostCallback?.call(
    '{"type":"connected","payload":{"roomCode":"$code","transport":"loopback"}}',
  );
}

void simulateIncomingDataForTest(String rawJson) {
  final escaped = rawJson.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
  _currentCallback?.call('{"type":"data","payload":{"raw":"$escaped"}}');
}

void simulatePeerLeftForTest() {
  _currentCallback?.call('{"type":"peer_left","payload":{}}');
}

void resetLoopbackForTest() {
  _loopbackRooms.clear();
  _activeRoomCode = null;
  _activeIsHost = false;
  _currentVariant = 'classic';
  _simulatedInitialRoomCode = '';
}
