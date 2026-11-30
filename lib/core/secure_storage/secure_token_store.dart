import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureTokenStore {
  SecureTokenStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  Future<String?> read(String key) => _storage.read(key: key);

  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  Future<void> delete(String key) => _storage.delete(key: key);

  Future<String?> readToken(String provider) => read(_tokenKey(provider));

  Future<void> writeToken(String provider, String token) =>
      write(_tokenKey(provider), token);

  Future<void> deleteToken(String provider) => delete(_tokenKey(provider));

  String _tokenKey(String provider) => 'token_$provider';
}
