import 'dart:convert';
import 'package:flutter/material.dart';
import 'care.dart';

// Never forward free-form model output, health information or provider tokens.
String productSearch(String kind, String name) {
  const types = {
    'cleanser': 'شوینده صورت',
    'cream': 'مرطوب کننده صورت',
    'serum': 'سرم صورت',
    'spf': 'ضد آفتاب',
    'other': 'مراقبت پوست',
  };
  const keywords = [
    'آبرسان',
    'پاک کننده',
    'تونر',
    'میسلار',
    'ژل',
    'فوم',
    'کرم',
    'بالم',
    'مینرال',
    'بی رنگ',
    'فاقد چربی',
    'بدون عطر',
    'نیاسینامید',
    'هیالورونیک',
    'سرامید',
    'گلیسیرین',
    'زینک',
    'پانتنول',
    'ملایم',
  ];
  final normalized = name
      .replaceAll('‌', ' ')
      .replaceAll('ي', 'ی')
      .replaceAll('ك', 'ک');
  final terms = keywords.where(normalized.contains).take(2).toList();
  return [
    if (kind != 'other' || terms.isEmpty) types[kind] ?? types['other']!,
    ...terms,
  ].join(' ');
}

typedef Listing = ({int id, String title, String? image});

// The AI's short product phrase is the query. Symbols and extra words go.
String searchQuery(String name) => name
    .replaceAll(RegExp(r'[^\u0600-\u06FF\u200Ca-zA-Z0-9 ]'), ' ')
    .split(' ')
    .where((w) => w.isNotEmpty)
    .take(6)
    .join(' ');

// null until the first search, false when that search failed.
final digikalaOk = ValueNotifier<bool?>(null);

List<Listing> parseProducts(String json) {
  final items = <int, Listing>{};
  for (final p in jsonDecode(json) as List) {
    if (p is! Map) continue;
    final id = p['id'], title = p['title'], image = p['image'];
    if (id is! int || id <= 0 || title is! String || title.trim().isEmpty) {
      continue;
    }
    items[id] = (
      id: id,
      title: title.trim(),
      image: image is String && image.startsWith('https://') ? image : null,
    );
  }
  return items.values.take(20).toList();
}

final _cache = <String, (DateTime, List<Listing>)>{};
final _inFlight = <String, Future<List<Listing>>>{};
Future<void> _queue = Future.value();
DateTime _last = DateTime(0);

// One page load at a time, spaced out, and remembered for six hours.
Future<List<Listing>> searchProducts(String query) {
  final cached = _cache[query];
  if (cached != null && DateTime.now().difference(cached.$1).inHours < 6)
    return Future.value(cached.$2);
  final existing = _inFlight[query];
  if (existing != null) return existing;
  final job = _queue.then((_) => _load(query)).whenComplete(() {
    _inFlight.remove(query);
  });
  _inFlight[query] = job;
  _queue = job.then<void>((_) {}, onError: (_) {});
  return job;
}

Future<List<Listing>> _load(String query) async {
  final hit = _cache[query];
  if (hit != null && DateTime.now().difference(hit.$1).inHours < 6) {
    return hit.$2;
  }
  final wait = const Duration(seconds: 4) - DateTime.now().difference(_last);
  if (wait > Duration.zero) await Future<void>.delayed(wait);
  try {
    // Allow the expansion and route animations to finish before initializing
    // Android's WebView on the platform thread.
    await WidgetsBinding.instance.endOfFrame;
    final json = await bridge
        .invokeMethod<String>('digikalaProducts', query)
        .timeout(const Duration(seconds: 35));
    final items = parseProducts(json ?? '[]');
    if (items.isEmpty) throw const FormatException();
    _cache.remove(query);
    if (_cache.length >= 40) _cache.remove(_cache.keys.first);
    _cache[query] = (DateTime.now(), items);
    digikalaOk.value = true;
    return items;
  } catch (_) {
    // Hide the feature only if it has never worked in this session.
    digikalaOk.value ??= false;
    rethrow;
  } finally {
    _last = DateTime.now();
  }
}

class ProductMatches extends StatefulWidget {
  const ProductMatches(
    this.query, {
    this.found,
    this.picked = const [],
    super.key,
  });
  final String query;
  final List<Listing>? found;
  final List<Listing> picked;
  @override
  State<ProductMatches> createState() => _ProductMatchesState();
}

class _ProductMatchesState extends State<ProductMatches> {
  List<Listing>? loaded;
  bool busy = false, failed = false;

  Future<void> load() async {
    if (busy || loaded != null || widget.found != null) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      loaded = await searchProducts(widget.query);
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> open(Uri target) async {
    try {
      await bridge.invokeMethod<void>('digikala', target.toString());
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('مرورگر در دسترس نیست.')));
    }
  }

  Widget card(Listing item) => InkWell(
    onTap: () =>
        open(Uri.https('www.digikala.com', '/product/dkp-${item.id}/')),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: item.image == null
              ? const Icon(Icons.image_not_supported_outlined)
              : Image.network(
                  item.image!,
                  cacheWidth: 300,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) =>
                      const Icon(Icons.image_not_supported_outlined),
                ),
        ),
        if (widget.picked.any((p) => p.id == item.id))
          const Text('انتخاب هوش مصنوعی', style: hint, maxLines: 1),
        Text(fa(item.title), maxLines: 2, overflow: TextOverflow.ellipsis),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final picked = widget.picked.map((p) => p.id).toSet();
    final items = [
      ...widget.picked,
      for (final item in widget.found ?? loaded ?? const <Listing>[])
        if (!picked.contains(item.id)) item,
    ];
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: const Text('محصولات دیجی‌کالا'),
      onExpansionChanged: (open) {
        if (open) load();
      },
      children: [
        if (busy) const LinearProgressIndicator(),
        if (failed)
          TextButton(onPressed: load, child: const Text('تلاش دوباره')),
        if (items.isNotEmpty)
          SizedBox(
            height: 380,
            child: GridView.builder(
              scrollDirection: Axis.horizontal,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisExtent: 140,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
              ),
              itemCount: items.length,
              itemBuilder: (_, i) => card(items[i]),
            ),
          ),
        TextButton(
          onPressed: () => open(
            Uri.https('www.digikala.com', '/search/', {'q': widget.query}),
          ),
          child: const Text('مشاهده‌ی بیشتر در دیجی‌کالا'),
        ),
      ],
    );
  }
}
