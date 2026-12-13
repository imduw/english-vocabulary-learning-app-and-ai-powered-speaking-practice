import 'token_storage.dart';
import 'auth_token_storage_factory_stub.dart'
    if (dart.library.js_interop) 'auth_token_storage_factory_web.dart'
    as platform;

TokenStorage createAuthTokenStorage() {
  const useInsecureLanStorage = bool.fromEnvironment(
    'LEXI_INSECURE_LAN_WEB',
    defaultValue: false,
  );
  if (useInsecureLanStorage) return platform.createLanTokenStorage();
  return SecureTokenStorage();
}
