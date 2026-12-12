import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_config.dart';
import '../../auth/application/auth_controller.dart';
import '../data/deepgram_transcriber.dart';
import '../data/speech_token_client.dart';
import '../data/stt_socket_stub.dart'
    if (dart.library.io) '../data/stt_socket_io.dart';
import '../domain/speech_models.dart';
import '../platform/audio_capture.dart';
import '../platform/platform_audio_capture.dart';
import 'speech_session.dart';

final microphonePermissionProvider = Provider<MicrophonePermission>(
  (_) => DeviceMicrophonePermission(),
);

final audioCaptureProvider = Provider<AudioCapture>(
  (_) => PlatformAudioCapture(),
);

final speechTokenClientProvider = Provider<SpeechTokenClient>(
  (_) => SpeechTokenClient(baseUri: ApiConfig.baseUri),
);

final transcriberConnectorProvider = Provider<TranscriberConnector>((ref) {
  return (language) async {
    String? accessToken;
    try {
      accessToken =
          (await ref
                  .read(authControllerProvider.notifier)
                  .getValidAccessSession())
              ?.accessToken;
    } catch (_) {
      throw const SpeechFailure(SpeechFailureCode.network);
    }
    if (accessToken == null) {
      throw const SpeechFailure(SpeechFailureCode.unauthenticated);
    }
    final grant = await ref
        .read(speechTokenClientProvider)
        .fetch(accessToken: accessToken, language: language);
    final socket = await connectSttSocket(grant.websocketUrl, {
      'authorization': 'Bearer ${grant.accessToken}',
    });
    return TranscriberLease(
      DeepgramTranscriber(socket),
      maxSession: grant.maxSession,
    );
  };
});

/// Creates an independent session; the caller owns and disposes it.
final speechSessionFactoryProvider = Provider<SpeechSession Function()>((ref) {
  return () => SpeechSession(
    permission: ref.read(microphonePermissionProvider),
    capture: ref.read(audioCaptureProvider),
    connect: ref.read(transcriberConnectorProvider),
  );
});
