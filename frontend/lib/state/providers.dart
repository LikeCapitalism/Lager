import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/scan_service.dart';
import 'app_state.dart';
import 'models.dart';

final apiClientProvider = Provider<ApiClient>((ref) {
  final url = ref.watch(appStateProvider.select((s) => s.serverUrl));
  return ApiClient(
    baseUrl: url,
    session: () => ref.read(appStateProvider).session,
    onTokens: (tokens) =>
        ref.read(appStateProvider.notifier).updateTokens(tokens),
    onExpired: () => ref.read(appStateProvider.notifier).signOut(),
  );
});

final authServiceProvider = Provider(
  (ref) => AuthService(ref.watch(apiClientProvider)),
);

final scanServiceProvider = Provider(
  (ref) => ScanService(ref.watch(apiClientProvider)),
);

final scopeProvider = Provider<String?>((ref) {
  final session = ref.watch(appStateProvider.select((s) => s.session));
  if (session == null) return null;
  return '${session.user.id}:${session.workspace?.id}';
});

final workspaceProvider = Provider<Workspace?>(
  (ref) => ref.watch(appStateProvider.select((s) => s.session?.workspace)),
);

ApiClient _scoped(Ref ref) {
  ref.watch(scopeProvider);
  return ref.watch(apiClientProvider);
}

final statsProvider = FutureProvider<DashboardStats>((ref) async {
  final json = await _scoped(ref).get('/dashboard/stats');
  return DashboardStats.fromJson(json as Map<String, dynamic>);
});

final activityProvider = FutureProvider<List<Movement>>((ref) async {
  final rows = await _scoped(ref).get('/movements', query: {'limit': '25'});
  return [
    for (final row in rows as List<dynamic>)
      Movement.fromJson(row as Map<String, dynamic>),
  ];
});

class ItemQuery {
  const ItemQuery({
    this.search = '',
    this.filter = StockFilter.all,
    this.category,
  });

  final String search;
  final StockFilter filter;
  final String? category;

  Map<String, String> toQuery() => {
    if (search.trim().isNotEmpty) 'q': search.trim(),
    'filter': filter.name,
    'category': ?category,
  };
}

class ItemQueryController extends Notifier<ItemQuery> {
  @override
  ItemQuery build() => const ItemQuery();

  void search(String text) => state = ItemQuery(
    search: text,
    filter: state.filter,
    category: state.category,
  );

  void filter(StockFilter filter) =>
      state = ItemQuery(search: state.search, filter: filter);

  void category(String category) => state = ItemQuery(
    search: state.search,
    category: state.category == category ? null : category,
  );
}

final itemQueryProvider = NotifierProvider<ItemQueryController, ItemQuery>(
  ItemQueryController.new,
);

Future<List<Item>> _fetchItems(ApiClient api, Map<String, String> query) async {
  final rows = await api.get('/items', query: query);
  return [
    for (final row in rows as List<dynamic>)
      Item.fromJson(row as Map<String, dynamic>),
  ];
}

final itemsProvider = FutureProvider<List<Item>>((ref) {
  final query = ref.watch(itemQueryProvider);
  return _fetchItems(_scoped(ref), query.toQuery());
});

final itemSearchProvider = FutureProvider.autoDispose
    .family<List<Item>, String>(
      (ref, search) => _fetchItems(_scoped(ref), {
        if (search.trim().isNotEmpty) 'q': search.trim(),
      }),
    );

final categoriesProvider = FutureProvider<List<String>>((ref) async {
  final rows = await _scoped(ref).get('/items/categories');
  return [for (final c in rows as List<dynamic>) c as String];
});

final itemProvider = FutureProvider.autoDispose.family<Item, String>((
  ref,
  id,
) async {
  final json = await _scoped(ref).get('/items/$id');
  return Item.fromJson(json as Map<String, dynamic>);
});

final alertsProvider = FutureProvider<List<StockAlert>>((ref) async {
  final rows = await _scoped(ref).get('/alerts');
  return [
    for (final row in rows as List<dynamic>)
      StockAlert.fromJson(row as Map<String, dynamic>),
  ];
});

final locationsProvider = FutureProvider<List<String>>((ref) async {
  final rows = await _scoped(ref).get('/locations');
  return [
    for (final row in rows as List<dynamic>)
      (row as Map<String, dynamic>)['name'] as String,
  ];
});

final inventoryProvider = Provider((ref) => Inventory(ref));

class Inventory {
  Inventory(this._ref);

  final Ref _ref;

  ApiClient get _api => _ref.read(apiClientProvider);

  void refreshAll() {
    _ref
      ..invalidate(statsProvider)
      ..invalidate(activityProvider)
      ..invalidate(itemsProvider)
      ..invalidate(itemSearchProvider)
      ..invalidate(itemProvider)
      ..invalidate(alertsProvider)
      ..invalidate(categoriesProvider)
      ..invalidate(locationsProvider);
  }

  Future<Item> fetch(String id) async {
    final json = await _api.get('/items/$id');
    return Item.fromJson(json as Map<String, dynamic>);
  }

  Future<Movement> adjust({
    required String itemId,
    required MovementType type,
    required int quantity,
    String? reason,
    String? toLocation,
  }) async {
    final json = await _api.post('/movements', {
      'itemId': itemId,
      'type': type.wire,
      'quantity': quantity,
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      if (toLocation != null && toLocation.trim().isNotEmpty)
        'toLocation': toLocation.trim(),
    });
    refreshAll();
    return Movement.fromJson(json as Map<String, dynamic>);
  }

  Future<Item> create(Map<String, Object?> body) async {
    final json = await _api.post('/items', body);
    refreshAll();
    return Item.fromJson(json as Map<String, dynamic>);
  }

  Future<Item> update(String id, Map<String, Object?> body) async {
    final json = await _api.patch('/items/$id', body);
    refreshAll();
    return Item.fromJson(json as Map<String, dynamic>);
  }

  Future<void> delete(String id) async {
    await _api.delete('/items/$id');
    refreshAll();
  }

  Future<void> dismissAlert(String itemId) async {
    await _api.post('/alerts/$itemId/dismiss');
    _ref
      ..invalidate(alertsProvider)
      ..invalidate(statsProvider);
  }

  Future<String> exportCsv() => _api.getText('/items/export');

  Future<Workspace> updateWorkspace(Map<String, Object?> body) async {
    final id = _ref.read(workspaceProvider)!.id;
    final json = await _api.patch('/workspaces/$id', body);
    final workspace = Workspace.fromJson(json as Map<String, dynamic>);
    _ref.read(appStateProvider.notifier).replaceWorkspace(workspace);
    _ref.invalidate(statsProvider);
    return workspace;
  }

  Future<void> deleteWorkspace() async {
    final id = _ref.read(workspaceProvider)!.id;
    await _api.delete('/workspaces/$id');
    final profile = await _ref.read(authServiceProvider).me();
    final app = _ref.read(appStateProvider.notifier);
    if (profile.workspaces.isEmpty) {
      app.signOut();
    } else {
      app.replaceProfile(profile.user, profile.workspaces);
    }
  }
}
