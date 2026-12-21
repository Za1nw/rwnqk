import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/modules/search/controllers/search_history_storage.dart';
import 'package:rwnaqk_frontend/modules/search/controllers/search_suggestions_service.dart';
import 'package:rwnaqk_frontend/modules/search/models/search_suggestion_item.dart';
import 'package:rwnaqk_frontend/modules/search/providers/search_providers.dart';
import 'package:rwnaqk_frontend/modules/search/utils/arabic_normalizer.dart';

class _InMemoryHistory implements ISearchHistoryStorage {
  _InMemoryHistory(this.items);
  List<String> items;

  @override
  Future<void> clear() async => items = [];

  @override
  Future<List<String>> load() async => items;

  @override
  Future<void> save(List<String> newItems) async => items = newItems;
}

class _NoopSuggestions implements ISearchSuggestionsDataSource {
  @override
  Future<List<String>> fetchSuggestions({
    String? query,
    int limit = 10,
    cancelToken,
  }) async =>
      const [];

  @override
  Future<List<SearchSuggestionItem>> fetchStructuredSuggestions({
    String? query,
    int limit = 10,
    cancelToken,
  }) async =>
      const [];
}

void main() {
  test('ArabicNormalizer matches Laravel normalization rules', () {
    expect(ArabicNormalizer.normalize('أحذية'), 'احذيه');
    expect(ArabicNormalizer.normalize('أَحْذِيَة'), 'احذيه');
    expect(ArabicNormalizer.normalize('إكسسوارات'), 'اكسسوارات');
    expect(ArabicNormalizer.normalize('آلة'), 'اله');
    expect(ArabicNormalizer.normalize('مــقــاس   رجالى  '), 'مقاس رجالي');
    expect(ArabicNormalizer.normalize('  NiKe   Air  '), 'nike air');
  });

  test('normalizeCacheKey unifies Arabic spelling variants', () {
    expect(
      ApiSearchSuggestionsDataSource.normalizeCacheKey('أحذية', 8),
      ApiSearchSuggestionsDataSource.normalizeCacheKey('احذيه', 8),
    );
    expect(
      ApiSearchSuggestionsDataSource.normalizeCacheKey('أَحْذِيَة', 8),
      ApiSearchSuggestionsDataSource.normalizeCacheKey('  احذيه  ', 8),
    );
  });

  test('searchSuggestionsProvider matches Arabic history using normalization',
      () async {
    final container = ProviderContainer(
      overrides: [
        searchHistoryStorageProvider
            .overrideWithValue(_InMemoryHistory(['أحذية رياضية', 'ساعة كلاسيك'])),
        searchSuggestionsDataSourceProvider
            .overrideWithValue(_NoopSuggestions()),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(productSearchProvider.notifier);
    await Future<void>.delayed(Duration.zero);

    notifier.onQueryChanged('احذيه');
    final suggestions = container.read(searchSuggestionsProvider);
    expect(suggestions, contains('أحذية رياضية'));
    expect(suggestions, isNot(contains('ساعة كلاسيك')));
  });
}
