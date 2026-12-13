import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_config.dart';
import '../../../features/auth/application/auth_controller.dart';
import '../data/ai_api_client.dart';

final aiApiClientProvider = Provider<AiApiClient>((ref) {
  final client = AiApiClient(
    baseUri: ApiConfig.baseUri,
    allowDevelopmentHttp:
        ApiConfig.isLocalDevelopment || ApiConfig.allowInsecureLanHttp,
    session: () async {
      final session = await ref
          .read(authControllerProvider.notifier)
          .getValidAccessSession();
      final auth = ref.read(authControllerProvider);
      if (!auth.isAuthenticated ||
          session == null ||
          session.owner.toLowerCase() != auth.userId.toLowerCase()) {
        return null;
      }
      return session;
    },
  );
  ref.onDispose(client.close);
  return client;
});
