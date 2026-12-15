import 'package:material_ui/material_ui.dart';

import '../data/store_api.dart';
import 'commerce.dart';

/// The category declares its filterable attributes. The storefront renders
/// those declarations instead of assuming that every product is a shirt.
class CatalogueSearch extends StatefulWidget {
  const CatalogueSearch({super.key, required this.api});
  final StoreApi api;
  @override
  State<CatalogueSearch> createState() => _CatalogueSearchState();
}

class _CatalogueSearchState extends State<CatalogueSearch> {
  final search = TextEditingController(),
      minimum = TextEditingController(),
      maximum = TextEditingController(),
      tag = TextEditingController();
  final attributes = <String, TextEditingController>{};
  String? category, brand, seller;
  String sort = 'relevance';
  bool stock = false, sale = false, featured = false;
  int rating = 0, offset = 0, revision = 0, filtersReset = 0;
  Map<String, dynamic> applied = {'limit': '24', 'offset': '0'};
  @override
  void dispose() {
    search.dispose();
    minimum.dispose();
    maximum.dispose();
    tag.dispose();
    for (final c in attributes.values) {
      c.dispose();
    }
    super.dispose();
  }

  List<Map<String, dynamic>> categories(dynamic value, [String prefix = '']) =>
      [
        for (final c in rows(value)) ...[
          {...c, 'label': '$prefix${c['name']}'},
          ...categories(c['children'], '$prefix${c['name']} / '),
        ],
      ];
  void apply() {
    String price(String value) => '${int.parse(value) * 10}';
    setState(() {
      offset = 0;
      revision++;
      applied = {
        'limit': '24',
        'offset': '0',
        'sort': sort,
        if (search.text.trim().isNotEmpty) 'search': search.text.trim(),
        if (category != null) 'category': category,
        if (brand != null) 'brand': brand,
        if (seller != null) 'seller': seller,
        if (tag.text.trim().isNotEmpty) 'tag': tag.text.trim(),
        if (minimum.text.trim().isNotEmpty)
          'min_price': price(minimum.text.trim()),
        if (maximum.text.trim().isNotEmpty)
          'max_price': price(maximum.text.trim()),
        if (rating > 0) 'min_rating': '$rating',
        if (stock) 'in_stock': 'true',
        if (sale) 'on_sale': 'true',
        if (featured) 'featured': 'true',
        if (category != null)
          'attribute': [
            for (final e in attributes.entries.where(
              (e) =>
                  e.key.startsWith('$category/') &&
                  e.value.text.trim().isNotEmpty,
            ))
              '${e.key.split('/').last}:${e.value.text.trim()}',
          ],
      };
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Find your next favourite')),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              heading(
                'Find exactly your kind of thing',
                'Filter the live catalogue by maker, price, availability and the details that matter to each category.',
              ),
              LiveView(
                load: () async => [
                  await widget.api.request('GET', 'shop/categories'),
                  await widget.api.request('GET', 'shop/brands'),
                  await widget.api.request('GET', 'shop/sellers'),
                ],
                builder: (data, _) => panel(
                  ExpansionTile(
                    key: ValueKey(filtersReset),
                    initiallyExpanded: true,
                    tilePadding: EdgeInsets.zero,
                    title: const Text('Refine your search'),
                    children: [
                      TextField(
                        controller: search,
                        decoration: const InputDecoration(
                          labelText: 'Product or keyword',
                        ),
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: category,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Category',
                        ),
                        items: [
                          const DropdownMenuItem<String>(
                            value: null,
                            child: Text('All categories'),
                          ),
                          for (final c in categories(data[0]))
                            DropdownMenuItem(
                              value: '${c['slug']}',
                              child: Text('${c['label']}'),
                            ),
                        ],
                        onChanged: (v) => setState(() => category = v),
                      ),
                      const SizedBox(height: 16),
                      for (final option in [
                        (data[1], 'Brand', brand),
                        (data[2], 'Seller', seller),
                      ]) ...[
                        DropdownButtonFormField<String>(
                          initialValue: option.$3,
                          isExpanded: true,
                          decoration: InputDecoration(labelText: option.$2),
                          items: [
                            DropdownMenuItem<String>(
                              value: null,
                              child: Text('Any ${option.$2.toLowerCase()}'),
                            ),
                            for (final row in rows(option.$1))
                              DropdownMenuItem(
                                value: '${row['slug']}',
                                child: Text('${row['name']}'),
                              ),
                          ],
                          onChanged: (v) => setState(() {
                            if (option.$2 == 'Brand') {
                              brand = v;
                            } else {
                              seller = v;
                            }
                          }),
                        ),
                        const SizedBox(height: 16),
                      ],
                      TextField(
                        controller: minimum,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Minimum price in whole toman',
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: maximum,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Maximum price in whole toman',
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: tag,
                        decoration: const InputDecoration(
                          labelText: 'Product tag',
                        ),
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<int>(
                        initialValue: rating,
                        decoration: const InputDecoration(
                          labelText: 'Customer rating',
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: 0,
                            child: Text('Any rating'),
                          ),
                          for (final r in [1, 2, 3, 4, 5])
                            DropdownMenuItem(
                              value: r,
                              child: Text('$r stars and above'),
                            ),
                        ],
                        onChanged: (v) => setState(() => rating = v!),
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: sort,
                        decoration: const InputDecoration(
                          labelText: 'Sort results',
                        ),
                        items: [
                          for (final e in {
                            'relevance': 'Best match',
                            'newest': 'Newest',
                            'oldest': 'Oldest',
                            'price_low': 'Price: low to high',
                            'price_high': 'Price: high to low',
                            'rating': 'Highest rated',
                            'popular': 'Most loved',
                            'bestselling': 'Best sellers',
                            'name': 'Name',
                          }.entries)
                            DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value),
                            ),
                        ],
                        onChanged: (v) => setState(() => sort = v!),
                      ),
                      CheckboxListTile(
                        title: const Text('In stock only'),
                        value: stock,
                        onChanged: (v) => setState(() => stock = v!),
                      ),
                      CheckboxListTile(
                        title: const Text('On sale only'),
                        value: sale,
                        onChanged: (v) => setState(() => sale = v!),
                      ),
                      CheckboxListTile(
                        title: const Text('Featured products'),
                        value: featured,
                        onChanged: (v) => setState(() => featured = v!),
                      ),
                      if (category != null)
                        LiveView(
                          key: ValueKey(category),
                          load: () => widget.api.request(
                            'GET',
                            'shop/categories/$category',
                          ),
                          builder: (detail, _) => Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final a in rows(
                                detail['attributes'],
                              ).where((a) => a['is_filterable'] == true)) ...[
                                const SizedBox(height: 16),
                                if ((a['choices'] as List? ?? []).isNotEmpty)
                                  DropdownButtonFormField<String>(
                                    decoration: InputDecoration(
                                      labelText: '${a['name']}',
                                    ),
                                    items: [
                                      const DropdownMenuItem<String>(
                                        value: null,
                                        child: Text('Any value'),
                                      ),
                                      for (final choice in a['choices'] as List)
                                        DropdownMenuItem(
                                          value: '$choice',
                                          child: Text('$choice'),
                                        ),
                                    ],
                                    onChanged: (v) {
                                      attributes
                                              .putIfAbsent(
                                                '$category/${a['code']}',
                                                () => TextEditingController(),
                                              )
                                              .text =
                                          v ?? '';
                                    },
                                  ),
                                if (a['type'] == 'boolean')
                                  DropdownButtonFormField<String>(
                                    decoration: InputDecoration(
                                      labelText: '${a['name']}',
                                    ),
                                    items: const [
                                      DropdownMenuItem<String>(
                                        value: null,
                                        child: Text('Any value'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'true',
                                        child: Text('Yes'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'false',
                                        child: Text('No'),
                                      ),
                                    ],
                                    onChanged: (v) {
                                      attributes
                                              .putIfAbsent(
                                                '$category/${a['code']}',
                                                () => TextEditingController(),
                                              )
                                              .text =
                                          v ?? '';
                                    },
                                  ),
                                if (a['type'] != 'boolean' &&
                                    (a['choices'] as List? ?? []).isEmpty)
                                  TextField(
                                    controller: attributes.putIfAbsent(
                                      '$category/${a['code']}',
                                      () => TextEditingController(),
                                    ),
                                    readOnly: a['type'] == 'date',
                                    onTap: a['type'] == 'date'
                                        ? () async {
                                            final date = await showDatePicker(
                                              context: context,
                                              initialDate: DateTime.now(),
                                              firstDate: DateTime(1900),
                                              lastDate: DateTime(2200),
                                            );
                                            if (date != null) {
                                              attributes['$category/${a['code']}']!
                                                  .text = day(
                                                date.toIso8601String(),
                                              );
                                            }
                                          }
                                        : null,
                                    decoration: InputDecoration(
                                      labelText:
                                          '${a['name']}${'${a['unit']}'.isEmpty ? '' : ' (${a['unit']})'}',
                                      helperText: '${a['help_text'] ?? ''}',
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        ),
                      const SizedBox(height: 20),
                      TextButton(
                        onPressed: () => setState(() {
                          search.clear();
                          minimum.clear();
                          maximum.clear();
                          tag.clear();
                          for (final c in attributes.values) {
                            c.clear();
                          }
                          category = null;
                          brand = null;
                          seller = null;
                          rating = 0;
                          stock = false;
                          sale = false;
                          featured = false;
                          sort = 'relevance';
                          offset = 0;
                          revision++;
                          filtersReset++;
                          applied = {'limit': '24', 'offset': '0'};
                        }),
                        child: const Text('Clear all filters'),
                      ),
                      ActionButton(
                        label: 'Apply filters',
                        icon: Icons.tune,
                        action: () async {
                          for (final value in [minimum.text, maximum.text]) {
                            if (value.trim().isNotEmpty &&
                                (int.tryParse(value.trim()) == null ||
                                    int.parse(value.trim()) < 0)) {
                              throw const FormatException(
                                'Enter a non-negative whole price.',
                              );
                            }
                          }
                          apply();
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              LiveView(
                key: ValueKey('$revision/$offset'),
                load: () => widget.api.request(
                  'GET',
                  'shop/products',
                  query: {...applied, 'offset': '$offset'},
                ),
                builder: (data, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    heading('${data['total']} matching products'),
                    if (rows(data).isEmpty)
                      const Text(
                        'Try removing a filter to see more of the collection.',
                      ),
                    for (final p in rows(data))
                      panel(
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('${p['name']}'),
                          subtitle: Text(
                            '${money(p['price'])} · ${p['in_stock'] == true ? 'In stock' : 'Out of stock'}',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => ProductScreen(
                                api: widget.api,
                                slug: '${p['slug']}',
                                ensureLogin: () async {
                                  if (widget.api.token != null) return true;
                                  await showDialog<bool>(
                                    context: context,
                                    builder: (_) => AuthDialog(api: widget.api),
                                  );
                                  return widget.api.token != null;
                                },
                                onCartChanged: () {},
                              ),
                            ),
                          ),
                        ),
                      ),
                    Wrap(
                      spacing: 12,
                      children: [
                        if (offset > 0)
                          TextButton(
                            onPressed: () => setState(() => offset -= 24),
                            child: const Text('Previous'),
                          ),
                        if (offset + 24 < (data['total'] as num))
                          TextButton(
                            onPressed: () => setState(() => offset += 24),
                            child: const Text('Next'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
