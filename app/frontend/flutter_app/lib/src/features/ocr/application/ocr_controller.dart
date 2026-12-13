import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/ocr_capture_service.dart';

final ocrCaptureServiceProvider = Provider<OcrCaptureService>((ref) {
  final service = DeviceOcrCaptureService();
  ref.onDispose(service.dispose);
  return service;
});

class OcrWordCandidate {
  const OcrWordCandidate({
    required this.word,
    required this.pos,
    required this.phonetic,
    required this.viMeaning,
    required this.enDefinition,
    required this.exampleContext,
  });

  final String word;
  final String pos;
  final String phonetic;
  final String viMeaning;
  final String enDefinition;
  final String exampleContext;
}

class OcrState {
  const OcrState({
    this.recognizedText = '',
    this.confidencePercent = 98,
    this.flashOn = false,
    this.isEditing = false,
    this.isProcessing = false,
    this.errorMessage,
    this.selectedWords = const {},
  });

  final String recognizedText;
  final int confidencePercent;
  final bool flashOn;
  final bool isEditing;
  final bool isProcessing;
  final String? errorMessage;
  final Set<String> selectedWords;

  OcrState copyWith({
    String? recognizedText,
    int? confidencePercent,
    bool? flashOn,
    bool? isEditing,
    bool? isProcessing,
    String? errorMessage,
    bool clearError = false,
    Set<String>? selectedWords,
  }) {
    return OcrState(
      recognizedText: recognizedText ?? this.recognizedText,
      confidencePercent: confidencePercent ?? this.confidencePercent,
      flashOn: flashOn ?? this.flashOn,
      isEditing: isEditing ?? this.isEditing,
      isProcessing: isProcessing ?? this.isProcessing,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      selectedWords: selectedWords ?? this.selectedWords,
    );
  }
}

class OcrController extends Notifier<OcrState> {
  final Map<String, OcrWordCandidate> _resolvedCandidates = {};
  static const Map<String, OcrWordCandidate> _knownDictionary = {
    'curious': OcrWordCandidate(
      word: 'curious',
      pos: 'TÍNH TỪ',
      phonetic: '/ˈkjʊr.i.əs/',
      viMeaning: 'tò mò, ham tìm hiểu',
      enDefinition: 'Wanting to know or learn something.',
      exampleContext: 'The best way to learn is to stay curious.',
    ),
    'opportunity': OcrWordCandidate(
      word: 'opportunity',
      pos: 'DANH TỪ',
      phonetic: '/ˌɒp.əˈtjuː.nə.ti/',
      viMeaning: 'cơ hội',
      enDefinition:
          'A set of circumstances that makes it possible to do something.',
      exampleContext: 'Every small discovery can lead to a new opportunity.',
    ),
    'consistent': OcrWordCandidate(
      word: 'consistent',
      pos: 'TÍNH TỪ',
      phonetic: '/kənˈsɪs.tənt/',
      viMeaning: 'kiên định, nhất quán',
      enDefinition: 'Acting or done in the same way over time.',
      exampleContext: 'Be consistent and enjoy the journey.',
    ),
  };

  @override
  OcrState build() => const OcrState();

  void toggleFlash() {
    state = state.copyWith(flashOn: !state.flashOn);
  }

  Future<bool> processImagePath(String filePath) async {
    state = state.copyWith(isProcessing: true, clearError: true);
    try {
      final text = await ref
          .read(ocrCaptureServiceProvider)
          .recognizeFromFile(filePath);
      if (text.isEmpty) {
        state = state.copyWith(
          isProcessing: false,
          errorMessage: 'Không phát hiện chữ trong ảnh. Hãy thử chụp rõ hơn.',
        );
        return false;
      }
      state = state.copyWith(recognizedText: text, isProcessing: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isProcessing: false,
        errorMessage: 'Lỗi nhận diện văn bản: $e',
      );
      return false;
    }
  }

  Future<bool> pickFromGallery() async {
    state = state.copyWith(isProcessing: true, clearError: true);
    try {
      final text = await ref
          .read(ocrCaptureServiceProvider)
          .pickAndRecognizeFromGallery();
      if (text == null) {
        state = state.copyWith(isProcessing: false);
        return false;
      }
      if (text.isEmpty) {
        state = state.copyWith(
          isProcessing: false,
          errorMessage: 'Không phát hiện chữ trong ảnh đã chọn.',
        );
        return false;
      }
      state = state.copyWith(recognizedText: text, isProcessing: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isProcessing: false,
        errorMessage: 'Không thể đọc ảnh từ thư viện: $e',
      );
      return false;
    }
  }

  void startEditing() {
    state = state.copyWith(isEditing: true);
  }

  void cancelEditing() {
    state = state.copyWith(isEditing: false);
  }

  void saveEditing(String updatedText) {
    final trimmed = updatedText.trim();
    state = state.copyWith(
      recognizedText: trimmed.isNotEmpty ? trimmed : state.recognizedText,
      isEditing: false,
    );
  }

  void toggleWordSelection(String word) {
    final key = word.toLowerCase();
    final next = Set<String>.from(state.selectedWords);
    if (next.contains(key)) {
      next.remove(key);
    } else {
      next.add(key);
    }
    state = state.copyWith(selectedWords: next);
  }

  void clearWordSelection() {
    state = state.copyWith(selectedWords: const {});
  }

  void resetSession() {
    _resolvedCandidates.clear();
    state = const OcrState();
  }

  void resetForNewImage() {
    _resolvedCandidates.clear();
    state = OcrState(flashOn: state.flashOn);
  }

  void updateResolvedCandidate(OcrWordCandidate candidate) {
    _resolvedCandidates[candidate.word.toLowerCase()] = candidate;
    state = state.copyWith(
      selectedWords: Set<String>.from(state.selectedWords),
    );
  }

  List<OcrWordCandidate> get candidates {
    final matches = <OcrWordCandidate>[];
    final seen = <String>{};
    final words = RegExp(r"[A-Za-z]+(?:'[A-Za-z]+)?")
        .allMatches(state.recognizedText);

    for (final match in words) {
      final key = match.group(0)!.toLowerCase();
      if (key.length < 2 || seen.contains(key)) continue;
      seen.add(key);
      matches.add(lookupWord(key));
      if (matches.length >= 40) break;
    }

    if (matches.isNotEmpty) return matches;

    final lower = state.recognizedText.toLowerCase();
    final fallbackMatches = _knownDictionary.values
        .where((entry) => lower.contains(entry.word))
        .toList();
    if (fallbackMatches.isNotEmpty) return fallbackMatches;
    return _knownDictionary.values.toList();
  }

  OcrWordCandidate lookupWord(String word) {
    final key = word.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    return _resolvedCandidates[key] ??
        _knownDictionary[key] ??
        OcrWordCandidate(
          word: key.isEmpty ? word : key,
          pos: 'TỪ VỰNG',
          phonetic: '—',
          viMeaning: '',
          enDefinition: '',
          exampleContext: '',
        );
  }
}

final ocrControllerProvider = NotifierProvider<OcrController, OcrState>(
  OcrController.new,
);
