import 'dart:js_interop';

final Map<String, String> _fallbackStorage = <String, String>{};

@JS('window.localStorage.getItem')
external JSString? _localStorageGetItem(JSString key);

@JS('window.localStorage.setItem')
external void _localStorageSetItem(JSString key, JSString value);

@JS('window.localStorage.removeItem')
external void _localStorageRemoveItem(JSString key);

String? readItem(String key) {
  try {
    return _localStorageGetItem(key.toJS)?.toDart;
  } catch (_) {
    return _fallbackStorage[key];
  }
}

void writeItem(String key, String value) {
  _fallbackStorage[key] = value;
  try {
    _localStorageSetItem(key.toJS, value.toJS);
  } catch (_) {
    // Fallback already updated if localStorage is restricted.
  }
}

void removeItem(String key) {
  _fallbackStorage.remove(key);
  try {
    _localStorageRemoveItem(key.toJS);
  } catch (_) {
    // Fallback already updated if localStorage is restricted.
  }
}

void clearAll() {
  _fallbackStorage.clear();
}
