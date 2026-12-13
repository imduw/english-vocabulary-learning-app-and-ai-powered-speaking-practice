import 'token_storage.dart';

TokenStorage createLanTokenStorage() {
  throw UnsupportedError(
    'LAN session storage is only available in Flutter Web builds.',
  );
}
