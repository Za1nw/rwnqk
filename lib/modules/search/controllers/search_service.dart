import 'package:rwnaqk_frontend/core/services/firebase/firebase_remote_config_service.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

class SearchService {
  List<String> initialHistory() => const [];

  List<String> initialRecommendations() =>
      FirebaseRemoteConfigService.instance.current.searchTrendingTerms;

  List<HomeProductItem> sampleProducts(int count, {required int seed}) {
    return const [];
  }

  List<HomeProductItem> runLocalSearch({
    required List<HomeProductItem> source,
    required String rawQuery,
  }) {
    final q = rawQuery.trim().toLowerCase();

    if (q.isEmpty) {
      return <HomeProductItem>[];
    }

    return source.where((item) {
      return item.title.toLowerCase().contains(q);
    }).toList();
  }

  List<String> commitToHistory({
    required List<String> currentHistory,
    required String query,
    int maxLength = 10,
  }) {
    final text = query.trim();
    if (text.isEmpty) {
      return currentHistory;
    }

    final updated = currentHistory.toList();
    updated.removeWhere((e) => e.toLowerCase() == text.toLowerCase());
    updated.insert(0, text);

    if (updated.length > maxLength) {
      updated.removeRange(maxLength, updated.length);
    }

    return updated;
  }
}
