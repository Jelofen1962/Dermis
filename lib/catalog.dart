import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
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

typedef Listing = ({int id, String title});
typedef CatalogPage = ({List<Listing> items, bool more});
CatalogPage parseCatalog((List<int>, int) input) {
  final data = jsonDecode(utf8.decode(input.$1))['data'];
  final items = <int, Listing>{};
  for (final p in data['products'] as List) {
    if (p is! Map) continue;
    final id = p['id'], title = p['title_fa'];
    if (id is! int ||
        id <= 0 ||
        title is! String ||
        title.trim().isEmpty ||
        title.length > 300)
      continue;
    items[id] = (id: id, title: title.trim());
  }
  final pages = data['pager']?['total_pages'];
  return (
    items: items.values.toList(),
    more: items.isNotEmpty && pages is int && input.$2 < pages,
  );
}

Future<CatalogPage> searchCatalog(
  http.Client client,
  String query,
  int page,
) async {
  final url = Uri.https('api.digikala.com', '/v1/search/', {
    'q': query,
    'page': '$page',
  });
  final response = await client.send(
    http.Request('GET', url)
      ..headers['Accept'] = 'application/json'
      ..followRedirects = false,
  );
  if (response.statusCode != 200 ||
      response.headers['content-type']?.startsWith('text/html') == true) {
    await response.stream.listen(null).cancel();
    throw const FormatException();
  }
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in response.stream) {
    if (bytes.length + chunk.length > 4000000) throw const FormatException();
    bytes.add(chunk);
  }
  return compute(parseCatalog, (bytes.takeBytes(), page));
}

class ProductMatches extends StatefulWidget {
  const ProductMatches(this.query, {super.key});
  final String query;
  @override
  State<ProductMatches> createState() => _ProductMatchesState();
}

class _ProductMatchesState extends State<ProductMatches> {
  final items = <int, Listing>{};
  http.Client? client;
  int page = 1;
  bool more = false, failed = false, expanded = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    client?.close();
    super.dispose();
  }

  Future<void> load() async {
    if (client != null) return;
    final active = http.Client();
    setState(() {
      client = active;
      failed = false;
    });
    try {
      final data = await searchCatalog(
        active,
        widget.query,
        page,
      ).timeout(const Duration(seconds: 14));
      if (!mounted) return;
      final count = items.length;
      for (final item in data.items) {
        items[item.id] = item;
      }
      more = data.more && items.length > count;
      page++;
    } catch (_) {
      failed = true;
    } finally {
      active.close();
      if (mounted) setState(() => client = null);
    }
  }

  Future<void> open([int? id]) async {
    final target = id == null
        ? Uri.https('www.digikala.com', '/search/', {'q': widget.query})
        : Uri.https('www.digikala.com', '/product/dkp-$id/');
    try {
      await bridge.invokeMethod<void>('digikala', target.toString());
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('مرورگر در دسترس نیست.')));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      gap,
      Text('دیجی‌کالا، ${widget.query}', style: hint),
      if (client != null) const LinearProgressIndicator(),
      if (failed)
        const Text(
          'دریافت فهرست ممکن نشد. برنامه‌ی شما همچنان در دسترس است.',
          style: hint,
        ),
      if (!failed && client == null && items.isEmpty)
        const Text('محصولی پیدا نشد.', style: hint),
      for (final item in items.values.take(expanded ? items.length : 2))
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(fa(item.title)),
          trailing: const Icon(Icons.open_in_new, size: 18),
          onTap: () => open(item.id),
        ),
      if (items.length > 2)
        TextButton(
          onPressed: () => setState(() => expanded = !expanded),
          child: Text(
            expanded ? 'نمایش کمتر' : 'نمایش همه (${fa(items.length)})',
          ),
        ),
      if (client == null &&
          (failed || more && expanded || more && items.length <= 2))
        TextButton(
          onPressed: load,
          child: Text(failed ? 'تلاش دوباره' : 'محصولات بیشتر'),
        ),
      TextButton(
        onPressed: () => open(),
        child: const Text('جست‌وجو در دیجی‌کالا'),
      ),
    ],
  );
}
