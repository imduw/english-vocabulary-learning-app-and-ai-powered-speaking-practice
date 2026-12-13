import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/lexi_tag.dart';
import '../../../data/local/app_database.dart';
import '../../../data/local/platform_database.dart';
import '../../../data/repositories/learning_repository.dart';
import '../../../data/sync/sync_queue.dart';
import '../../auth/application/auth_controller.dart';

const String kDefaultLocalOwnerId = kGuestLocalOwnerId;

String localOwnerIdForAuth(AuthState auth) =>
    auth.isAuthenticated ? checkedId(auth.userId) : kGuestLocalOwnerId;

enum VocabFilter { all, newWord, due, learned }

class VocabCardItem {
  const VocabCardItem({
    required this.id,
    required this.deckId,
    required this.word,
    required this.meaning,
    required this.phonetic,
    required this.example,
    required this.status,
    required this.createdAt,
    this.isDirty = true,
    this.syncedAt,
  });

  final String id;
  final String deckId;
  final String word;
  final String meaning;
  final String phonetic;
  final String example;
  final String status; // 'Mới' | 'Đến hạn' | 'Đã học'
  final String createdAt;
  final bool isDirty;
  final String? syncedAt;

  LexiTagTone get statusTone => switch (status) {
    'Đến hạn' => LexiTagTone.warning,
    'Đã học' => LexiTagTone.info,
    _ => LexiTagTone.success,
  };

  factory VocabCardItem.fromRecord(LocalRecord record) {
    final data = record.data;
    final tags = (data['tags'] as List?)?.cast<String>() ?? const <String>[];
    String status = 'Mới';
    if (tags.contains('Đến hạn')) {
      status = 'Đến hạn';
    } else if (tags.contains('Đã học')) {
      status = 'Đã học';
    }
    return VocabCardItem(
      id: data['id'] as String,
      deckId: data['deck_id'] as String,
      word: (data['word'] as String?) ?? '',
      meaning: (data['meaning'] as String?) ?? '',
      phonetic: (data['phonetic'] as String?) ?? '',
      example:
          (data['source_sentence'] as String?) ??
          (data['ai_example'] as String?) ??
          '',
      status: status,
      createdAt: (data['created_at'] as String?) ?? '',
      isDirty: record.isDirty,
      syncedAt: record.syncedAt,
    );
  }
}

class VocabularyState {
  const VocabularyState({
    this.items = const [],
    this.defaultDeckId,
    this.filter = VocabFilter.all,
    this.searchQuery = '',
    this.isLoading = false,
    this.errorMessage,
    this.pendingMutationCount,
  });

  final List<VocabCardItem> items;
  final String? defaultDeckId;
  final VocabFilter filter;
  final String searchQuery;
  final bool isLoading;
  final String? errorMessage;
  final int? pendingMutationCount;

  int get totalCount => items.length;
  int get newCount => items.where((e) => e.status == 'Mới').length;
  int get dueCount => items.where((e) => e.status == 'Đến hạn').length;
  int get learnedCount => items.where((e) => e.status == 'Đã học').length;
  int get pendingSyncCount =>
      pendingMutationCount ?? items.where((e) => e.isDirty).length;

  List<VocabCardItem> get filteredItems {
    final q = searchQuery.trim().toLowerCase();
    return items.where((item) {
      final matchesFilter = switch (filter) {
        VocabFilter.all => true,
        VocabFilter.newWord => item.status == 'Mới',
        VocabFilter.due => item.status == 'Đến hạn',
        VocabFilter.learned => item.status == 'Đã học',
      };
      final matchesSearch =
          q.isEmpty ||
          item.word.toLowerCase().contains(q) ||
          item.meaning.toLowerCase().contains(q);
      return matchesFilter && matchesSearch;
    }).toList();
  }

  VocabCardItem? findById(String id) {
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  VocabularyState copyWith({
    List<VocabCardItem>? items,
    String? defaultDeckId,
    VocabFilter? filter,
    String? searchQuery,
    bool? isLoading,
    String? errorMessage,
    int? pendingMutationCount,
    bool clearError = false,
  }) {
    return VocabularyState(
      items: items ?? this.items,
      defaultDeckId: defaultDeckId ?? this.defaultDeckId,
      filter: filter ?? this.filter,
      searchQuery: searchQuery ?? this.searchQuery,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      pendingMutationCount: pendingMutationCount ?? this.pendingMutationCount,
    );
  }
}

final localDatabaseOwnerProvider = Provider<String>((ref) {
  return localOwnerIdForAuth(ref.watch(authControllerProvider));
});

final learningDatabaseProvider = FutureProvider<AppDatabase>((ref) async {
  final owner = ref.watch(localDatabaseOwnerProvider);
  final db = await openLearningDatabase(owner);
  if (db.owner != owner) {
    await db.close();
    throw StateError('Opened database owner mismatch');
  }
  ref.onDispose(db.close);
  return db;
});

final learningRepositoryProvider = FutureProvider<LearningRepository>((
  ref,
) async {
  final db = await ref.watch(learningDatabaseProvider.future);
  return LearningRepository(db);
});

class VocabularyController extends Notifier<VocabularyState> {
  String? _ownerId;
  int _loadGeneration = 0;

  @override
  VocabularyState build() {
    _ownerId = localOwnerIdForAuth(ref.read(authControllerProvider));
    ref.listen<AuthState>(authControllerProvider, (previous, next) {
      final nextOwner = localOwnerIdForAuth(next);
      if (nextOwner == _ownerId) return;
      _ownerId = nextOwner;
      _loadGeneration++;
      state = const VocabularyState(isLoading: true);
      Future.microtask(load);
    });
    Future.microtask(load);
    return const VocabularyState(isLoading: true);
  }

  Future<LearningRepository> _repo() =>
      ref.read(learningRepositoryProvider.future);

  Future<String> _ensureDefaultDeck(LearningRepository repo) async {
    if (state.defaultDeckId != null) return state.defaultDeckId!;
    final decks = await repo.list('deck', limit: 1);
    if (decks.isNotEmpty) {
      return decks.first.data['id'] as String;
    }
    return repo.create('deck', {
      'name': 'Kho từ vựng của tôi',
      'description': 'Từ vựng học theo ngữ cảnh thực tế',
    });
  }

  Future<void> load() async {
    if (!ref.mounted) return;
    final generation = _loadGeneration;
    final owner = _ownerId;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final repo = await _repo();
      final deckId = await _ensureDefaultDeck(repo);
      final records = await repo.list('card', limit: 500);
      final pendingMutationCount = await SyncQueue(repo.store).length;
      if (!_isCurrentLoad(generation, owner)) return;
      state = state.copyWith(
        items: records.map(VocabCardItem.fromRecord).toList(),
        defaultDeckId: deckId,
        pendingMutationCount: pendingMutationCount,
        isLoading: false,
      );
    } catch (e) {
      if (!_isCurrentLoad(generation, owner)) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Không thể tải kho từ vựng: $e',
      );
    }
  }

  bool _isCurrentLoad(int generation, String? owner) =>
      ref.mounted && generation == _loadGeneration && owner == _ownerId;

  void setFilter(VocabFilter filter) {
    state = state.copyWith(filter: filter);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  Future<String> createCard({
    required String word,
    required String meaning,
    String phonetic = '',
    String example = '',
  }) async {
    final repo = await _repo();
    final deckId = await _ensureDefaultDeck(repo);
    final id = await repo.create('card', {
      'deck_id': deckId,
      'word': word.trim(),
      'meaning': meaning.trim(),
      if (phonetic.trim().isNotEmpty) 'phonetic': phonetic.trim(),
      if (example.trim().isNotEmpty) 'source_sentence': example.trim(),
      'tags': const ['Mới'],
    });
    await load();
    return id;
  }

  Future<void> updateCard({
    required String id,
    required String word,
    required String meaning,
    String phonetic = '',
    String example = '',
  }) async {
    final repo = await _repo();
    await repo.update('card', id, {
      'word': word.trim(),
      'meaning': meaning.trim(),
      'phonetic': phonetic.trim().isEmpty ? null : phonetic.trim(),
      'source_sentence': example.trim().isEmpty ? null : example.trim(),
    });
    await load();
  }

  Future<void> deleteCard(String id) async {
    final repo = await _repo();
    await repo.remove('card', id);
    await load();
  }
}

final vocabularyControllerProvider =
    NotifierProvider<VocabularyController, VocabularyState>(
      VocabularyController.new,
    );
