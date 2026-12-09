import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    this.recognizedText =
        'The best way to learn is to stay curious. Every small discovery can lead to a new opportunity. Be consistent and enjoy the journey.',
    this.confidencePercent = 98,
    this.flashOn = false,
    this.isEditing = false,
    this.selectedWords = const {'opportunity'},
  });

  final String recognizedText;
  final int confidencePercent;
  final bool flashOn;
  final bool isEditing;
  final Set<String> selectedWords;

  OcrState copyWith({
    String? recognizedText,
    int? confidencePercent,
    bool? flashOn,
    bool? isEditing,
    Set<String>? selectedWords,
  }) {
    return OcrState(
      recognizedText: recognizedText ?? this.recognizedText,
      confidencePercent: confidencePercent ?? this.confidencePercent,
      flashOn: flashOn ?? this.flashOn,
      isEditing: isEditing ?? this.isEditing,
      selectedWords: selectedWords ?? this.selectedWords,
    );
  }
}

class OcrController extends Notifier<OcrState> {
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
      enDefinition: 'A set of circumstances that makes it possible to do something.',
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

  List<OcrWordCandidate> get candidates {
    final lower = state.recognizedText.toLowerCase();
    final matches = _knownDictionary.values
        .where((entry) => lower.contains(entry.word))
        .toList();
    if (matches.isNotEmpty) return matches;
    return _knownDictionary.values.toList();
  }

  OcrWordCandidate lookupWord(String word) {
    final key = word.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    return _knownDictionary[key] ??
        OcrWordCandidate(
          word: key.isEmpty ? word : key,
          pos: 'TỪ VỰNG',
          phonetic: '/ˈwɜːd/',
          viMeaning: 'từ được chọn từ văn bản OCR',
          enDefinition: 'Selected word from scanned English context.',
          exampleContext: state.recognizedText,
        );
  }
}

final ocrControllerProvider = NotifierProvider<OcrController, OcrState>(
  OcrController.new,
);

