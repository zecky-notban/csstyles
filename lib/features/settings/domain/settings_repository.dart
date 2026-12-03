abstract interface class SettingsRepository {
  Stream<String?> watch(String key);

  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> remove(String key);
}
