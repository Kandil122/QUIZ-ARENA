import 'package:shared_preferences/shared_preferences.dart';

class TriviaTokenStore {
  TriviaTokenStore({this._preferences});

  static const String tokenKey = 'opentdb_session_token';

  SharedPreferences? _preferences;
  String? _memoryToken;

  Future<SharedPreferences> get _prefs async =>
      _preferences ??= await SharedPreferences.getInstance();

  Future<String?> getToken() async {
    if (_memoryToken != null) {
      return _memoryToken;
    }

    _memoryToken = (await _prefs).getString(tokenKey);
    return _memoryToken;
  }

  Future<void> saveToken(String token) async {
    _memoryToken = token;
    await (await _prefs).setString(tokenKey, token);
  }

  Future<void> clearToken() async {
    _memoryToken = null;
    await (await _prefs).remove(tokenKey);
  }
}
