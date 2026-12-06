import 'dart:js_interop';

typedef P2PRawEventHandler = void Function(String rawEventJson);

@JS('window.oxoP2P.setCallback')
external void _jsSetCallback(JSFunction cb);

@JS('window.oxoP2P.setVariant')
external void _jsSetVariant(JSString variantName);

@JS('window.oxoP2P.fetchRooms')
external void _jsFetchRooms(JSString requestId);

@JS('window.oxoP2P.deleteRoom')
external void _jsDeleteRoom(JSString code, JSString requestId);

@JS('window.oxoP2P.hostRoom')
external void _jsHostRoom(JSString code);

@JS('window.oxoP2P.joinRoom')
external void _jsJoinRoom(JSString code);

@JS('window.oxoP2P.send')
external void _jsSend(JSString rawJson);

@JS('window.oxoP2P.disconnect')
external void _jsDisconnect();

@JS('window.oxoP2P.getInitialRoomFromUrl')
external JSString _jsGetInitialRoomFromUrl();

@JS('window.oxoP2P.buildInviteUrl')
external JSString _jsBuildInviteUrl(JSString code);

@JS('window.oxoP2P.clearRoomFromUrl')
external void _jsClearRoomFromUrl();

P2PRawEventHandler? _dartCallback;

void _onJsEvent(JSString rawJson) {
  _dartCallback?.call(rawJson.toDart);
}

void setEventCallback(P2PRawEventHandler callback) {
  _dartCallback = callback;
  try {
    _jsSetCallback(_onJsEvent.toJS);
  } catch (_) {}
}

void setRoomVariant(String variantName) {
  try {
    _jsSetVariant(variantName.toJS);
  } catch (_) {}
}

void fetchRooms(String requestId) {
  try {
    _jsFetchRooms(requestId.toJS);
  } catch (_) {
    _dartCallback?.call(
      '{"type":"rooms_list","payload":{"requestId":"$requestId","rooms":[]}}',
    );
  }
}

void deleteRoom(String code, String requestId) {
  try {
    _jsDeleteRoom(code.toJS, requestId.toJS);
  } catch (_) {
    _dartCallback?.call(
      '{"type":"room_deleted","payload":{"requestId":"$requestId","roomCode":"$code","ok":true}}',
    );
  }
}

void hostRoom(String code) {
  try {
    _jsHostRoom(code.toJS);
  } catch (_) {}
}

void joinRoom(String code) {
  try {
    _jsJoinRoom(code.toJS);
  } catch (_) {}
}

void sendPayload(String rawJson) {
  try {
    _jsSend(rawJson.toJS);
  } catch (_) {}
}

void disconnect() {
  try {
    _jsDisconnect();
  } catch (_) {}
}

String getInitialRoomFromUrl() {
  try {
    return _jsGetInitialRoomFromUrl().toDart;
  } catch (_) {
    return '';
  }
}

void setSimulatedInitialRoomForTest(String code) {}

String buildInviteUrl(String code) {
  try {
    return _jsBuildInviteUrl(code.toJS).toDart;
  } catch (_) {
    return '?room=$code';
  }
}

void clearRoomFromUrl() {
  try {
    _jsClearRoomFromUrl();
  } catch (_) {}
}

void seedRoomForTest({
  required String roomCode,
  String status = 'waiting',
  String variant = 'classic',
  int? updatedAt,
  bool isStale = false,
}) {}

void simulateIncomingPeerConnectionForTest(String code) {}

void simulateIncomingDataForTest(String rawJson) {}

void simulatePeerLeftForTest() {}

void resetLoopbackForTest() {}
