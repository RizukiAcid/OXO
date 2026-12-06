import 'dart:js_interop';

@JS('window.oxoSyncTheme')
external void _jsSyncDomTheme(JSBoolean isDark);

void syncDomTheme(bool isDark) {
  try {
    _jsSyncDomTheme(isDark.toJS);
  } catch (_) {}
}
