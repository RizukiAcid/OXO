final Map<String, String> _memoryStorage = <String, String>{};

String? readItem(String key) => _memoryStorage[key];

void writeItem(String key, String value) {
  _memoryStorage[key] = value;
}

void removeItem(String key) {
  _memoryStorage.remove(key);
}

void clearAll() {
  _memoryStorage.clear();
}
