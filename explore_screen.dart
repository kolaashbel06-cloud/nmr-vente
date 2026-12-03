import 'dart:async';
import 'package:flutter/material.dart';
import '../data/explore_service.dart';
import '../data/repository.dart';
import '../data/seller_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});
  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _search = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  Timer? _debounce;
  Timer? _suggestDebounce;

  ExploreFilters _filters = ExploreFilters();
  List<Category> _cats = [];
  final List<Product> _items = [];
  List<String> _suggestions = [];
  int _page = 0;
  bool _loading = false;
  bool _hasMore = true;
  bool _error = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    Repo.categories().then((c) {
      if (mounted) setState(() => _cats = c);
    }).catchError((_) {});
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) _loadMore();
    });
    exploreCategory.addListener(_onCategoryRequest);
    exploreFocusTick.addListener(_onFocusRequest);
    _reload();
  }

  @override
  void dispose() {
    exploreCategory.removeListener(_onCategoryRequest);
    exploreFocusTick.removeListener(_onFocusRequest);
    _debounce?.cancel();
    _suggestDebounce?.cancel();
    _search.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onCategoryRequest() {
    final id = exploreCategory.value;
    if (id == null) return;
    final cat = _cats.where((c) => c.id == id);
    _filters = ExploreFilters()
      ..categoryId = id
      ..categoryName = cat.isEmpty ? null : cat.first.name;
    _search.clear();
    exploreCategory.value = null;
    _reload();
  }

  void _onFocusRequest() => _focus.requestFocus();

  Future<void> _reload() async {
    final id = ++_request;
    setState(() {
      _items.clear();
      _page = 0;
      _hasMore = true;
      _error = false;
      _loading = true;
    });
    try {
      final r = await ExploreService.search(_search.text, _filters, 0);
      if (!mounted || id != _request) return;
      setState(() {
        _items.addAll(r);
        _hasMore = r.length == ExploreService.pageSize;
        _loading = false;
      });
    } catch (_) {
      if (mounted && id == _request) {
        setState(() {
          _error = true;
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore || _error) return;
    final id = _request;
    setState(() => _loading = true);
    try {
      final r = await ExploreService.search(_search.text, _filters, _page + 1);
      if (!mounted || id != _request) return;
      setState(() {
        _page++;
        _items.addAll(r);
        _hasMore = r.length == ExploreService.pageSize;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), _reload);
    _suggestDebounce?.cancel();
    _suggestDebounce = Timer(const Duration(milliseconds: 250), () async {
      final s = await ExploreService.suggest(v).catchError((_) => <String>[]);
      if (mounted) setState(() => _suggestions = s);
    });
    setState(() {});
  }

  void _pickSuggestion(String s) {
    _search.text = s;
    _search.selection = TextSelection.collapsed(offset: s.length);
    _focus.unfocus();
    setState(() => _suggestions = []);
    _reload();
  }

  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<ExploreFilters>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FilterSheet(initial: _filters.copy(), cats: _cats),
    );
    if (result != null) {
      _filters = result;
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final showSuggestions = _focus.hasFocus && _search.text.trim().length >= 2 && _suggestions.isNotEmpty;
    return SafeArea(
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
          child: Row(children: [
            const GradientText('Explorer',
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
            const Spacer(),
            PopupMenuButton<String>(
              tooltip: 'Trier',
              icon: const Icon(Icons.sort, color: Brand.cyan),
              onSelected: (v) {
                _filters.sort = v;
                _reload();
              },
              itemBuilder: (_) => [
                for (final e in ExploreService.sortLabels.entries)
                  CheckedPopupMenuItem(
                      value: e.key, checked: _filters.sort == e.key, child: Text(e.value)),
              ],
            ),
            Stack(children: [
              IconButton(
                  icon: const Icon(Icons.tune, color: Brand.magenta), onPressed: _openFilters),
              if (_filters.active)
                const Positioned(
                    right: 8,
                    top: 8,
                    child: CircleAvatar(radius: 5, backgroundColor: Brand.yellow)),
            ]),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
          child: TextField(
            controller: _search,
            focusNode: _focus,
            onChanged: _onChanged,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) {
              setState(() => _suggestions = []);
              _reload();
            },
            decoration: InputDecoration(
              hintText: 'Nom, mot-clé, créateur, format…',
              prefixIcon: const Icon(Icons.search, color: Brand.magenta),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _search.clear();
                        setState(() => _suggestions = []);
                        _reload();
                      }),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: const BorderSide(color: Brand.violet, width: 2)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: const BorderSide(color: Brand.magenta, width: 2.2)),
            ),
          ),
        ),
        if (_filters.categoryName != null || _filters.format != null || _filters.priceType != 'all')
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              children: [
                if (_filters.categoryName != null)
                  _chip(_filters.categoryName!, () {
                    _filters.categoryId = null;
                    _filters.categoryName = null;
                    _reload();
                  }),
                if (_filters.priceType != 'all')
                  _chip(_filters.priceType == 'free' ? 'Gratuit' : 'Payant', () {
                    _filters.priceType = 'all';
                    _reload();
                  }),
                if (_filters.format != null)
                  _chip(_filters.format!, () {
                    _filters.format = null;
                    _reload();
                  }),
              ],
            ),
          ),
        if (showSuggestions)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Brand.violet.withAlpha(120)),
            ),
            child: Column(children: [
              for (final s in _suggestions)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.north_west, size: 18),
                  title: Text(s),
                  onTap: () => _pickSuggestion(s),
                ),
            ]),
          ),
        Expanded(child: _results()),
      ]),
    );
  }

  Widget _chip(String label, VoidCallback onDelete) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Chip(
          label: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
          backgroundColor: Brand.violet.withAlpha(70),
          side: const BorderSide(color: Brand.violet),
          onDeleted: onDelete,
        ),
      );

  Widget _results() {
    if (_error && _items.isEmpty) {
      return ListView(children: [
        const SizedBox(height: 40),
        const EmptyState(
            icon: Icons.wifi_off, message: 'Connexion impossible. Vérifie ton Internet.'),
        const SizedBox(height: 12),
        Center(child: TextButton(onPressed: _reload, child: const Text('Réessayer'))),
      ]);
    }
    if (_loading && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_items.isEmpty) {
      return ListView(children: const [
        SizedBox(height: 40),
        EmptyState(
            icon: Icons.search_off,
            message: 'Aucun résultat. Essaie d\'autres mots ou retire des filtres.'),
      ]);
    }
    return RefreshIndicator(
      onRefresh: _reload,
      child: CustomScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 14,
                crossAxisSpacing: 12,
                childAspectRatio: 0.62,
              ),
              delegate: SliverChildBuilderDelegate(
                (_, i) => ProductCard(_items[i], grid: true),
                childCount: _items.length,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                  child: _loading
                      ? const CircularProgressIndicator()
                      : (_hasMore ? const SizedBox.shrink() : const Text('— Fin des résultats —'))),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial, required this.cats});
  final ExploreFilters initial;
  final List<Category> cats;
  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late ExploreFilters f;
  late final TextEditingController _min;
  late final TextEditingController _max;

  @override
  void initState() {
    super.initState();
    f = widget.initial;
    _min = TextEditingController(text: f.minPrice?.toString() ?? '');
    _max = TextEditingController(text: f.maxPrice?.toString() ?? '');
  }

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Filtres', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          const SizedBox(height: 14),
          const Text('Catégorie', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            for (final c in widget.cats)
              ChoiceChip(
                label: Text(c.name),
                selected: f.categoryId == c.id,
                onSelected: (v) => setState(() {
                  f.categoryId = v ? c.id : null;
                  f.categoryName = v ? c.name : null;
                }),
              ),
          ]),
          const SizedBox(height: 16),
          const Text('Prix', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'all', label: Text('Tous')),
              ButtonSegment(value: 'free', label: Text('Gratuit')),
              ButtonSegment(value: 'paid', label: Text('Payant')),
            ],
            selected: {f.priceType},
            onSelectionChanged: (s) => setState(() => f.priceType = s.first),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _min,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Prix min (FCFA)'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _max,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Prix max (FCFA)'),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          const Text('Format', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            for (final fmt in SellerService.formatLabels)
              ChoiceChip(
                label: Text(fmt),
                selected: f.format == fmt,
                onSelected: (v) => setState(() => f.format = v ? fmt : null),
              ),
          ]),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context, ExploreFilters()..sort = f.sort),
                child: const Text('Réinitialiser'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Brand.magenta),
                onPressed: () {
                  f.minPrice = int.tryParse(_min.text.trim());
                  f.maxPrice = int.tryParse(_max.text.trim());
                  Navigator.pop(context, f);
                },
                child: const Text('Appliquer'),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
