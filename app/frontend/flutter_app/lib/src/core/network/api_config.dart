/// Backend API configuration (override via --dart-define=LEXI_API_BASE_URL=...).
abstract final class ApiConfig {
  static const String baseUrl = String.fromEnvironment(
    'LEXI_API_BASE_URL',
    defaultValue: 'http://10.0.2.2:3000',
  );

  static Uri get baseUri => Uri.parse(baseUrl);

  static bool get isLocalDevelopment {
    final host = baseUri.host;
    return host == 'localhost' ||
        host == '127.0.0.1' ||
        host == '::1' ||
        host == '10.0.2.2' ||
        (allowInsecureLanHttp && _isPrivateIpv4(host));
  }

  static const bool allowInsecureLanHttp = bool.fromEnvironment(
    'LEXI_INSECURE_LAN_WEB',
    defaultValue: false,
  );

  static bool _isPrivateIpv4(String host) {
    final parts = host.split('.');
    if (parts.length != 4) return false;
    final octets = parts.map(int.tryParse).toList(growable: false);
    if (octets.any((octet) => octet == null || octet < 0 || octet > 255)) {
      return false;
    }
    final first = octets[0]!;
    final second = octets[1]!;
    return first == 10 ||
        (first == 172 && second >= 16 && second <= 31) ||
        (first == 192 && second == 168);
  }
}
