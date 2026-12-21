import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/app_filter_sheet.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/search/models/search_suggestion_item.dart';

/// الحالة غير القابلة للتعديل لمنظومة البحث [SearchState]
@immutable
class SearchState {
  const SearchState({
    this.history = const [],
    this.recommendations = const [],
    this.liveSuggestions = const [],
    this.structuredSuggestions = const [],
    this.discover = const [],
    this.results = const [],
    this.query = '',
    this.isLoading = false,
    this.isLoadingMore = false,
    this.currentPage = 1,
    this.lastPage = 1,
    this.totalResults = 0,
    this.hasMore = false,
    this.searchSequence = 0,
    this.activeFilters = 0,
    this.errorMessage,
    this.hasSearched = false,
    this.facets,
    this.filterResult,
  });

  final List<String> history;
  final List<String> recommendations;
  final List<String> liveSuggestions;
  final List<SearchSuggestionItem> structuredSuggestions;
  final List<HomeProductItem> discover;
  final List<HomeProductItem> results;
  final String query;
  final bool isLoading;
  final bool isLoadingMore;
  final int currentPage;
  final int lastPage;
  final int totalResults;
  final bool hasMore;
  final int searchSequence;
  final int activeFilters;
  final String? errorMessage;
  final bool hasSearched;
  final FilterFacets? facets;
  final AppFilterResult? filterResult;

  factory SearchState.initial() {
    return const SearchState(
      history: [],
      recommendations: [],
      liveSuggestions: [],
      structuredSuggestions: [],
      discover: [],
      results: [],
      query: '',
      isLoading: false,
      isLoadingMore: false,
      currentPage: 1,
      lastPage: 1,
      totalResults: 0,
      hasMore: false,
      searchSequence: 0,
      activeFilters: 0,
      errorMessage: null,
      hasSearched: false,
      facets: null,
      filterResult: null,
    );
  }

  SearchState copyWith({
    List<String>? history,
    List<String>? recommendations,
    List<String>? liveSuggestions,
    List<SearchSuggestionItem>? structuredSuggestions,
    List<HomeProductItem>? discover,
    List<HomeProductItem>? results,
    String? query,
    bool? isLoading,
    bool? isLoadingMore,
    int? currentPage,
    int? lastPage,
    int? totalResults,
    bool? hasMore,
    int? searchSequence,
    int? activeFilters,
    String? Function()? errorMessage,
    bool? hasSearched,
    FilterFacets? Function()? facets,
    AppFilterResult? Function()? filterResult,
  }) {
    return SearchState(
      history: history ?? this.history,
      recommendations: recommendations ?? this.recommendations,
      liveSuggestions: liveSuggestions ?? this.liveSuggestions,
      structuredSuggestions:
          structuredSuggestions ?? this.structuredSuggestions,
      discover: discover ?? this.discover,
      results: results ?? this.results,
      query: query ?? this.query,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      currentPage: currentPage ?? this.currentPage,
      lastPage: lastPage ?? this.lastPage,
      totalResults: totalResults ?? this.totalResults,
      hasMore: hasMore ?? this.hasMore,
      searchSequence: searchSequence ?? this.searchSequence,
      activeFilters: activeFilters ?? this.activeFilters,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
      hasSearched: hasSearched ?? this.hasSearched,
      facets: facets != null ? facets() : this.facets,
      filterResult: filterResult != null ? filterResult() : this.filterResult,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SearchState &&
        listEquals(other.history, history) &&
        listEquals(other.recommendations, recommendations) &&
        listEquals(other.liveSuggestions, liveSuggestions) &&
        listEquals(other.structuredSuggestions, structuredSuggestions) &&
        listEquals(other.discover, discover) &&
        listEquals(other.results, results) &&
        other.query == query &&
        other.isLoading == isLoading &&
        other.isLoadingMore == isLoadingMore &&
        other.currentPage == currentPage &&
        other.lastPage == lastPage &&
        other.totalResults == totalResults &&
        other.hasMore == hasMore &&
        other.searchSequence == searchSequence &&
        other.activeFilters == activeFilters &&
        other.errorMessage == errorMessage &&
        other.hasSearched == hasSearched &&
        other.facets == facets &&
        other.filterResult == filterResult;
  }

  @override
  int get hashCode => Object.hashAll([
        Object.hashAll(history),
        Object.hashAll(recommendations),
        Object.hashAll(liveSuggestions),
        Object.hashAll(structuredSuggestions),
        Object.hashAll(discover),
        Object.hashAll(results),
        query,
        isLoading,
        isLoadingMore,
        currentPage,
        lastPage,
        totalResults,
        hasMore,
        searchSequence,
        activeFilters,
        errorMessage,
        hasSearched,
        facets,
        filterResult,
      ]);
}

