import 'package:material_ui/material_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/store_api.dart';
import '../design/store_design.dart';
import 'feature_pages.dart';
import 'operator_pages.dart';
import 'live_updates.dart';

// API amounts remain in IRR. Only the presentation converts to toman.
double numeric(dynamic value) =>
    double.tryParse('${value is Map ? value['amount'] : value}') ?? 0;
String money(dynamic value) {
  final digits = (numeric(value) / 10).round().toString();
  return '${digits.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')} toman';
}

List<Map<String, dynamic>> rows(dynamic value) {
  if (value is Map) {
    value =
        value['items'] ??
        value['results'] ??
        value['tickets'] ??
        value['messages'] ??
        value['notifications'] ??
        value['entries'] ??
        value['awards'] ??
        value['clubs'] ??
        [];
  }
  return value is List
      ? value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : [];
}

Map<String, dynamic> record(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : {};
String day(dynamic value) => '${value ?? ''}'.split('T').first;
void notify(BuildContext context, Object message) =>
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$message'), behavior: SnackBarBehavior.floating),
    );
Widget heading(String text, [String? subtitle]) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 18),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        text,
        style: const TextStyle(
          fontFamily: 'Edit Serif',
          fontSize: 28,
          height: 1.2,
          letterSpacing: -.5,
          color: EditDesign.ink,
        ),
      ),
      if (subtitle != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            subtitle,
            style: const TextStyle(color: EditDesign.muted, height: 1.6),
          ),
        ),
    ],
  ),
);
Widget panel(Widget child) => Card(
  margin: const EdgeInsets.only(bottom: 18),
  child: Padding(
    padding: const EdgeInsets.all(24),
    child: SizedBox(width: double.infinity, child: child),
  ),
);
Widget amountLine(String title, dynamic amount, {bool bold = false}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 8),
  child: Row(
    children: [
      Expanded(child: Text(title)),
      Text(
        money(amount),
        style: TextStyle(
          fontWeight: bold ? FontWeight.w800 : FontWeight.normal,
        ),
      ),
    ],
  ),
);
Widget empty(String title, String detail) => panel(
  SizedBox(
    width: double.infinity,
    child: Column(
      children: [
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: const BoxDecoration(
            color: EditDesign.sage,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.shopping_bag_outlined,
            size: 32,
            color: EditDesign.ink,
          ),
        ),
        heading(title, detail),
        const SizedBox(height: 20),
      ],
    ),
  ),
);
Widget photo(String? url, {double size = 88}) => ClipRRect(
  borderRadius: BorderRadius.circular(14),
  child: SizedBox(
    width: size,
    height: size,
    child: url == null || url.isEmpty
        ? const ColoredBox(
            color: Color(0xFFE5E9E1),
            child: Icon(Icons.image_outlined),
          )
        : Image.network(
            url,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const ColoredBox(
              color: Color(0xFFE5E9E1),
              child: Icon(Icons.image_outlined),
            ),
          ),
  ),
);

/// Fetches once per screen refresh, retains explicit loading/error/retry states,
/// and never silently substitutes fictional customer records for API responses.
class LiveView extends StatefulWidget {
  const LiveView({super.key, required this.load, required this.builder});
  final Future<dynamic> Function() load;
  final Widget Function(dynamic data, VoidCallback refresh) builder;
  @override
  State<LiveView> createState() => _LiveViewState();
}

class _LiveViewState extends State<LiveView> {
  late Future<dynamic> future;
  @override
  void initState() {
    super.initState();
    future = widget.load();
  }

  void refresh() {
    if (!mounted) return;
    final next = widget.load();
    setState(() {
      future = next;
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Padding(
          padding: EdgeInsets.all(50),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(height: 18),
                Text(
                  'Getting everything ready…',
                  style: TextStyle(color: EditDesign.muted, fontSize: 13),
                ),
              ],
            ),
          ),
        );
      }
      if (snapshot.hasError) {
        return panel(
          Column(
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                color: EditDesign.muted,
                size: 32,
              ),
              const SizedBox(height: 12),
              const Text(
                'We could not load this just yet.',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text('${snapshot.error}'),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: refresh,
                child: const Text('Try again'),
              ),
            ],
          ),
        );
      }
      return widget.builder(snapshot.data, refresh);
    },
  );
}

/// An action owns its busy state so double taps cannot submit a second operation.
class ActionButton extends StatefulWidget {
  const ActionButton({
    super.key,
    required this.label,
    required this.action,
    this.icon = Icons.arrow_forward,
    this.secondary = false,
    this.onError,
  });
  final String label;
  final Future<void> Function() action;
  final IconData icon;
  final bool secondary;
  final void Function(Object)? onError;
  @override
  State<ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<ActionButton> {
  bool busy = false;
  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: widget.secondary
        ? FilledButton.styleFrom(
            backgroundColor: EditDesign.sage,
            foregroundColor: EditDesign.ink,
          )
        : null,
    onPressed: busy
        ? null
        : () async {
            setState(() => busy = true);
            try {
              await widget.action();
            } catch (e) {
              if (context.mounted) {
                if (widget.onError != null) {
                  widget.onError!(e);
                } else {
                  notify(context, e);
                }
              }
            } finally {
              if (mounted) setState(() => busy = false);
            }
          },
    icon: busy
        ? const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(widget.icon, size: 18),
    label: Text(busy ? 'Please wait…' : widget.label),
  );
}

class ProductScreen extends StatefulWidget {
  const ProductScreen({
    super.key,
    required this.api,
    required this.slug,
    required this.ensureLogin,
    required this.onCartChanged,
  });
  final StoreApi api;
  final String slug;
  final Future<bool> Function() ensureLogin;
  final VoidCallback onCartChanged;
  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  String? variant, offer;
  int quantity = 1, imageIndex = 0;
  bool added = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('The Edit / Product')),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: LiveView(
            load: () async => [
              await widget.api.product(widget.slug),
              await widget.api.request(
                'GET',
                'shop/products/${widget.slug}/reviews',
              ),
              await widget.api.request(
                'GET',
                'shop/products/${widget.slug}/related',
              ),
            ],
            builder: (data, refresh) {
              final p = record(data[0]);
              final variants = rows(p['variants']);
              final offers = rows(p['offers']);
              final selected = variants
                  .where((v) => v['id'] == variant)
                  .firstOrNull;
              final sellerOptions = selected == null
                  ? offers.where((v) => v['variant'] == null).toList()
                  : rows(selected['sellers']);
              final selectedOffer = sellerOptions
                  .where((v) => v['id'] == offer)
                  .firstOrNull;
              final price =
                  selectedOffer?['price'] ?? selected?['price'] ?? p['price'];
              final available =
                  selectedOffer?['in_stock'] ??
                  selected?['in_stock'] ??
                  p['in_stock'] ??
                  false;
              final images = rows(p['images']);
              final image = selected?['image']?.toString().isNotEmpty == true
                  ? '${selected!['image']}'
                  : images.isEmpty
                  ? '${p['image'] ?? ''}'
                  : '${images[imageIndex.clamp(0, images.length - 1)]['url']}';
              final buyPanel = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${p['brand'] ?? p['category_name']}'.toUpperCase(),
                    style: const TextStyle(
                      letterSpacing: 2,
                      color: Colors.black54,
                    ),
                  ),
                  heading('${p['name']}', '${p['subtitle'] ?? ''}'),
                  Text(
                    '★ ${p['rating_average']} · ${p['rating_count']} reviews',
                  ),
                  const SizedBox(height: 20),
                  Text(
                    money(price),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (price is Map && price['is_discounted'] == true)
                    Text(
                      money(price['base_amount']),
                      style: const TextStyle(
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                  const SizedBox(height: 16),
                  Text(
                    '${p['description'] ?? p['summary']}',
                    style: const TextStyle(height: 1.7),
                  ),
                  if (variants.isNotEmpty) ...[
                    heading('Choose your option'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: variants
                          .map(
                            (v) => ChoiceChip(
                              label: Text(
                                '${v['label']}${v['in_stock'] == false ? ' · Sold out' : ''}',
                              ),
                              selected: variant == v['id'],
                              onSelected: v['in_stock'] == false
                                  ? null
                                  : (_) => setState(() {
                                      variant = '${v['id']}';
                                      offer = null;
                                      added = false;
                                    }),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 18),
                  DropdownButtonFormField<String>(
                    key: ValueKey(variant),
                    initialValue: '',
                    decoration: const InputDecoration(
                      labelText: 'Sold by',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: '',
                        child: Text('Best available offer'),
                      ),
                      ...sellerOptions.map(
                        (o) => DropdownMenuItem(
                          value: '${o['id']}',
                          child: Text(
                            '${o['seller'] is Map ? o['seller']['name'] : o['seller']} · ${money(o['price'])}',
                          ),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() {
                      offer = v == '' ? null : v;
                      added = false;
                    }),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      IconButton(
                        onPressed: quantity > 1
                            ? () => setState(() => quantity--)
                            : null,
                        icon: const Icon(Icons.remove),
                      ),
                      Text('$quantity'),
                      IconButton(
                        onPressed: quantity < 99
                            ? () => setState(() => quantity++)
                            : null,
                        icon: const Icon(Icons.add),
                      ),
                      const SizedBox(width: 16),
                      Text(
                        available == true
                            ? 'In stock · Ready to ship'
                            : 'Currently unavailable',
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (available == true)
                    ActionButton(
                      label: added ? 'Add another to bag' : 'Add to bag',
                      icon: Icons.shopping_bag_outlined,
                      action: () async {
                        if (variants.isNotEmpty && variant == null) {
                          notify(context, 'Choose an option first.');
                          return;
                        }
                        if (!await widget.ensureLogin()) return;
                        await widget.api.addToCart(
                          widget.slug,
                          quantity: quantity,
                          variant: variant,
                          offer: offer,
                        );
                        widget.onCartChanged();
                        if (context.mounted) {
                          setState(() => added = true);
                          notify(context, 'Added to your shopping bag.');
                        }
                      },
                    ),
                  if (added)
                    TextButton(
                      onPressed: () => Navigator.pop(context, 'cart'),
                      child: const Text('View bag & checkout →'),
                    ),
                  TextButton.icon(
                    onPressed: () async {
                      if (!await widget.ensureLogin()) return;
                      try {
                        await widget.api.likeProduct(
                          widget.slug,
                          p['liked'] != true,
                        );
                        refresh();
                      } catch (e) {
                        if (context.mounted) notify(context, e);
                      }
                    },
                    icon: Icon(
                      p['liked'] == true
                          ? Icons.favorite
                          : Icons.favorite_border,
                    ),
                    label: Text(
                      p['liked'] == true
                          ? 'Saved to your wishlist'
                          : 'Save to wishlist',
                    ),
                  ),
                  const Divider(),
                  const ListTile(
                    leading: Icon(Icons.local_shipping_outlined),
                    title: Text('Delivery options at checkout'),
                    subtitle: Text('Tracked delivery. Thoughtfully packed.'),
                  ),
                ],
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Text(
                      'THE EDIT / ${p['category_name'] ?? 'COLLECTION'} / ${p['name']}',
                      style: const TextStyle(
                        fontSize: 10,
                        letterSpacing: 1,
                        color: EditDesign.muted,
                      ),
                    ),
                  ),
                  LayoutBuilder(
                    builder: (context, c) {
                      final gallery = Column(
                        children: [
                          Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: EditDesign.sage,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            height: c.maxWidth > 760 ? 540 : 330,
                            width: double.infinity,
                            child: Image.network(
                              image,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) =>
                                  const Icon(Icons.image_outlined, size: 80),
                            ),
                          ),
                          Wrap(
                            spacing: 8,
                            children: List.generate(
                              images.length,
                              (i) => InkWell(
                                onTap: () => setState(() => imageIndex = i),
                                child: Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: i == imageIndex
                                          ? EditDesign.ink
                                          : EditDesign.line,
                                    ),
                                  ),
                                  child: photo('${images[i]['url']}', size: 64),
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                      return c.maxWidth > 760
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: gallery),
                                const SizedBox(width: 40),
                                Expanded(child: buyPanel),
                              ],
                            )
                          : Column(
                              children: [
                                gallery,
                                const SizedBox(height: 24),
                                buyPanel,
                              ],
                            );
                    },
                  ),
                  heading('Details & materials'),
                  panel(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('SKU: ${selected?['sku'] ?? p['sku']}'),
                        ...rows(p['attributes']).map(
                          (a) => ListTile(
                            title: Text('${a['name'] ?? a['code']}'),
                            trailing: Text('${a['value'] ?? ''}'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  heading('Customer reviews'),
                  ...rows(data[1]).map(
                    (r) => panel(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${'★' * (numeric(r['rating']).toInt())}  ${r['title']}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text('${r['body']}'),
                          Text(
                            '${r['author']} · ${day(r['created_at'])}',
                            style: const TextStyle(color: Colors.black54),
                          ),
                        ],
                      ),
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () async {
                      if (!await widget.ensureLogin()) return;
                      if (!context.mounted) return;
                      await reviewDialog(
                        context,
                        widget.api,
                        widget.slug,
                        record(p['own_review']),
                      );
                      refresh();
                    },
                    child: const Text('Write or edit your review'),
                  ),
                  heading('You may also like'),
                  Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: rows(data[2])
                        .map(
                          (r) => SizedBox(
                            width: 200,
                            child: InkWell(
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => ProductScreen(
                                    api: widget.api,
                                    slug: '${r['slug']}',
                                    ensureLogin: widget.ensureLogin,
                                    onCartChanged: widget.onCartChanged,
                                  ),
                                ),
                              ),
                              child: panel(
                                Column(
                                  children: [
                                    photo('${r['image']}', size: 140),
                                    Text('${r['name']}'),
                                    Text(money(r['price'])),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

Future<void> reviewDialog(
  BuildContext context,
  StoreApi api,
  String slug,
  Map<String, dynamic> review,
) async {
  await showDialog<void>(
    context: context,
    builder: (_) => EntryDialog(
      title: 'Your review',
      fields: {
        'rating': '${review['rating'] ?? 5}',
        'title': '${review['title'] ?? ''}',
        'body': '${review['body'] ?? ''}',
      },
      labels: const {
        'rating': 'Rating (1–5)',
        'title': 'Review headline',
        'body': 'Your experience',
      },
      submit: (values) async {
        final rating = int.tryParse(values['rating'] ?? '');
        if (rating == null || rating < 1 || rating > 5) {
          throw const FormatException('Choose a rating from 1 to 5.');
        }
        await api.request(
          'POST',
          'shop/products/$slug/reviews',
          body: {...values, 'rating': rating},
        );
      },
    ),
  );
}

/// Reusable validated editor for customer-owned data. The server remains the
/// authority for validation, ownership, prices, balances and stock availability.
/// Modal errors must remain above the modal barrier. A root snackbar is dimmed
/// behind a dialog and does not give reliable feedback for validation failures.
mixin DialogFeedback<T extends StatefulWidget> on State<T> {
  String? dialogErrorMessage;
  void reportError(Object error) {
    if (mounted) {
      setState(
        () =>
            dialogErrorMessage = '$error'.replaceFirst('FormatException: ', ''),
      );
    }
  }

  Widget? get dialogError => dialogErrorMessage == null
      ? null
      : Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Semantics(
            liveRegion: true,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFEFEC),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 18,
                    color: Color(0xFF9B5348),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      dialogErrorMessage!,
                      style: const TextStyle(
                        color: Color(0xFF9B5348),
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
}

class EntryDialog extends StatefulWidget {
  const EntryDialog({
    super.key,
    required this.title,
    required this.fields,
    required this.submit,
    this.labels = const {},
    this.optional = const {},
    this.submitLabel = 'Save',
  });
  final String title, submitLabel;
  final Map<String, String> fields, labels;
  final Set<String> optional;
  final Future<void> Function(Map<String, String>) submit;
  @override
  State<EntryDialog> createState() => _EntryDialogState();
}

class _EntryDialogState extends State<EntryDialog>
    with DialogFeedback<EntryDialog> {
  final form = GlobalKey<FormState>();
  late final controllers = widget.fields.map(
    (k, v) => MapEntry(k, TextEditingController(text: v)),
  );
  @override
  void dispose() {
    for (final c in controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SizedBox(
      width: 460,
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ?dialogError,
              ...controllers.entries.map(
                (e) => Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: TextFormField(
                    controller: e.value,
                    maxLines: e.key == 'body' || e.key == 'bio' ? 3 : 1,
                    decoration: InputDecoration(
                      labelText:
                          widget.labels[e.key] ?? e.key.replaceAll('_', ' '),
                      border: const OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        !widget.optional.contains(e.key) &&
                            (v == null || v.trim().isEmpty)
                        ? 'This field is required.'
                        : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      ActionButton(
        onError: reportError,
        label: widget.submitLabel,
        action: () async {
          if (!form.currentState!.validate()) return;
          await widget.submit(
            controllers.map((k, v) => MapEntry(k, v.text.trim())),
          );
          if (context.mounted) Navigator.pop(context);
        },
      ),
    ],
  );
}

class ShoppingBag extends StatefulWidget {
  const ShoppingBag({
    super.key,
    required this.api,
    required this.onChanged,
    required this.onCheckout,
    required this.onShop,
  });
  final StoreApi api;
  final VoidCallback onChanged, onCheckout, onShop;
  @override
  State<ShoppingBag> createState() => _ShoppingBagState();
}

class _ShoppingBagState extends State<ShoppingBag> {
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(24),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1050),
        child: LiveView(
          load: widget.api.cart,
          builder: (data, refresh) {
            final cart = record(data);
            final items = rows(cart['items']);
            Future<void> change(
              String method,
              String path, {
              Object? body,
            }) async {
              await widget.api.request(method, path, body: body);
              widget.onChanged();
              refresh();
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PageIntro(
                  eyebrow: 'A few good things',
                  title: 'Your shopping bag',
                  description:
                      '${cart['unit_count'] ?? 0} ${(cart['unit_count'] == 1) ? 'item' : 'items'}, thoughtfully chosen. Review your finds before checkout.',
                  icon: Icons.shopping_bag_outlined,
                ),
                if (items.isEmpty) ...[
                  empty(
                    'Your next favourite is waiting.',
                    'Explore the collection and add something you love.',
                  ),
                  FilledButton(
                    onPressed: widget.onShop,
                    child: const Text('Explore the collection'),
                  ),
                ] else ...[
                  ...items.map(
                    (item) => panel(
                      LayoutBuilder(
                        builder: (context, c) => Wrap(
                          spacing: 20,
                          runSpacing: 12,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            photo('${item['image']}'),
                            SizedBox(
                              width: c.maxWidth > 700 ? 300 : 180,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${item['name']}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  ),
                                  if (item['variant_label'] != null)
                                    Text('${item['variant_label']}'),
                                  Text(
                                    'Sold by ${item['seller'] ?? 'The Edit'}',
                                  ),
                                  Text(money(item['unit_price'])),
                                  if (item['in_stock'] == false)
                                    const Text(
                                      'No longer available. Remove before checkout.',
                                      style: TextStyle(color: Colors.red),
                                    ),
                                ],
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Decrease quantity',
                                  onPressed: numeric(item['quantity']) > 1
                                      ? () async {
                                          try {
                                            await change(
                                              'PATCH',
                                              'shop/cart/items/${item['id']}',
                                              body: {
                                                'quantity':
                                                    numeric(item['quantity'])
                                                        .toInt() -
                                                    1,
                                              },
                                            );
                                          } catch (e) {
                                            if (context.mounted) {
                                              notify(context, e);
                                            }
                                          }
                                        }
                                      : null,
                                  icon: const Icon(Icons.remove_circle_outline),
                                ),
                                Text('${item['quantity']}'),
                                IconButton(
                                  tooltip: 'Increase quantity',
                                  onPressed: () async {
                                    try {
                                      await change(
                                        'PATCH',
                                        'shop/cart/items/${item['id']}',
                                        body: {
                                          'quantity':
                                              numeric(item['quantity'])
                                                  .toInt() +
                                              1,
                                        },
                                      );
                                    } catch (e) {
                                      if (context.mounted) notify(context, e);
                                    }
                                  },
                                  icon: const Icon(Icons.add_circle_outline),
                                ),
                              ],
                            ),
                            Text(
                              money(item['line_total']),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            ActionButton(
                              label: 'Remove',
                              secondary: true,
                              icon: Icons.delete_outline,
                              action: () => change(
                                'DELETE',
                                'shop/cart/items/${item['id']}',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  panel(
                    Column(
                      children: [
                        amountLine('Subtotal', cart['subtotal']),
                        if (numeric(cart['discount_total']) > 0)
                          amountLine('Product savings', cart['discount_total']),
                        const Divider(),
                        amountLine('Bag total', cart['total'], bold: true),
                        const Text(
                          'Delivery and coupon discounts are calculated at checkout.',
                        ),
                        const SizedBox(height: 18),
                        FilledButton.icon(
                          onPressed: items.any((i) => i['in_stock'] == false)
                              ? null
                              : widget.onCheckout,
                          icon: const Icon(Icons.lock_outline),
                          label: const Text('Continue to checkout'),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: widget.onShop,
                    child: const Text('Continue shopping'),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    ),
  );
}

Future<void> editAddress(
  BuildContext context,
  StoreApi api, {
  Map<String, dynamic>? address,
}) async {
  final values = <String, String>{
    for (final k in [
      'label',
      'full_name',
      'phone',
      'country',
      'province',
      'city',
      'postal_code',
      'line1',
      'line2',
    ])
      k:
          '${address?[k] ?? (k == 'label'
                  ? 'Home'
                  : k == 'country'
                  ? 'US'
                  : '')}',
  };
  await showDialog<void>(
    context: context,
    builder: (_) => EntryDialog(
      title: address == null ? 'Add delivery address' : 'Edit delivery address',
      fields: values,
      labels: const {
        'label': 'Address label',
        'full_name': 'Recipient name',
        'phone': 'Phone number',
        'country': 'Country code (US, GB, IR…)',
        'province': 'State / province',
        'city': 'City',
        'postal_code': 'Postal code',
        'line1': 'Street address',
        'line2': 'Apartment, suite, etc. (optional)',
      },
      optional: const {'province', 'line2'},
      submit: (v) async {
        if (v['country']!.length != 2) {
          throw const FormatException('Use a two-letter country code.');
        }
        await api.request(
          address == null ? 'POST' : 'PATCH',
          address == null
              ? 'shop/addresses'
              : 'shop/addresses/${address['id']}',
          body: {...v, 'country': v['country']!.toUpperCase()},
        );
      },
    ),
  );
}

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key, required this.api, required this.onChanged});
  final StoreApi api;
  final VoidCallback onChanged;
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  String? addressId, shippingId;
  Map<String, dynamic>? coupon, order;
  final code = TextEditingController(), note = TextEditingController();
  @override
  void dispose() {
    code.dispose();
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('The Edit / Secure checkout'),
      actions: const [
        Padding(
          padding: EdgeInsets.only(right: 24),
          child: Icon(Icons.lock_outline, size: 19),
        ),
      ],
    ),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 950),
          child: order != null
              ? _confirmation()
              : LiveView(
                  load: () async => [
                    await widget.api.cart(),
                    await widget.api.addresses(),
                    await widget.api.shippingMethods(),
                    await widget.api.request('GET', 'wallet/balance'),
                  ],
                  builder: (data, refresh) {
                    final cart = record(data[0]);
                    final addresses = rows(data[1]);
                    final shipping = rows(data[2]);
                    final balance = record(data[3]);
                    addressId ??=
                        addresses
                            .where((a) => a['is_default'] == true)
                            .firstOrNull?['id']
                            ?.toString() ??
                        addresses.firstOrNull?['id']?.toString();
                    shippingId ??= shipping.firstOrNull?['id']?.toString();
                    final selectedShipping = shipping
                        .where((s) => s['id'] == shippingId)
                        .firstOrNull;
                    final subtotal = numeric(cart['total']);
                    final shippingCost = numeric(
                      selectedShipping?['cost'] ?? selectedShipping?['price'],
                    );
                    final discount = coupon?['is_valid'] == true
                        ? numeric(coupon?['discount'])
                        : 0.0;
                    if (rows(cart['items']).isEmpty) {
                      return empty(
                        'Your bag is empty',
                        'Add a product before checking out.',
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const PageIntro(
                          eyebrow: 'One step closer',
                          title: 'Make it yours.',
                          description: 'Your delivery details, a final review, and a secure payment.',
                          icon: Icons.lock_outline,
                        ),
                        const CheckoutSteps(),
                        CheckoutColumns(
                          children: [
                            panel(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  heading('Delivery address'),
                                  ...addresses.map(
                                    (a) => ListTile(
                                      selected: addressId == a['id'],
                                      leading: Icon(
                                        addressId == a['id']
                                            ? Icons.radio_button_checked
                                            : Icons.radio_button_off,
                                      ),
                                      onTap: () => setState(
                                        () => addressId = '${a['id']}',
                                      ),
                                      title: Text(
                                        '${a['full_name']} · ${a['label']}',
                                      ),
                                      subtitle: Text(
                                        '${a['line1']}, ${a['city']}, ${a['postal_code']}\n${a['phone']}',
                                      ),
                                      trailing: IconButton(
                                        tooltip: 'Edit address',
                                        icon: const Icon(Icons.edit_outlined),
                                        onPressed: () async {
                                          await editAddress(
                                            context,
                                            widget.api,
                                            address: a,
                                          );
                                          refresh();
                                        },
                                      ),
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () async {
                                      await editAddress(context, widget.api);
                                      refresh();
                                    },
                                    icon: const Icon(Icons.add),
                                    label: const Text('Add a new address'),
                                  ),
                                ],
                              ),
                            ),
                            panel(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  heading('Delivery method'),
                                  ...shipping.map(
                                    (s) => ListTile(
                                      selected: shippingId == s['id'],
                                      leading: Icon(
                                        shippingId == s['id']
                                            ? Icons.radio_button_checked
                                            : Icons.radio_button_off,
                                      ),
                                      onTap: () => setState(
                                        () => shippingId = '${s['id']}',
                                      ),
                                      title: Text(
                                        '${s['name']} · ${money(s['cost'] ?? s['price'])}',
                                      ),
                                      subtitle: Text(
                                        '${s['min_days']}–${s['max_days']} business days · ${s['description'] ?? ''}',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            panel(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  heading('Review your order'),
                                  ...rows(cart['items']).map(
                                    (i) => ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                        '${i['name']} ${i['variant_label'] ?? ''} × ${i['quantity']}',
                                      ),
                                      trailing: Text(money(i['line_total'])),
                                    ),
                                  ),
                                  const Divider(),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: code,
                                          onChanged: (_) {
                                            if (coupon != null) {
                                              setState(() => coupon = null);
                                            }
                                          },
                                          decoration: const InputDecoration(
                                            labelText: 'Coupon code',
                                            hintText: 'WELCOME',
                                            border: OutlineInputBorder(),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      ActionButton(
                                        label: 'Apply',
                                        action: () async {
                                          final result = await widget.api
                                              .previewCoupon(code.text.trim());
                                          setState(() => coupon = result);
                                          if (context.mounted &&
                                              result['is_valid'] != true) {
                                            notify(
                                              context,
                                              result['reason'] ??
                                                  'This coupon cannot be used.',
                                            );
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                  if (coupon?['is_valid'] == true)
                                    TextButton(
                                      onPressed: () => setState(() {
                                        coupon = null;
                                        code.clear();
                                      }),
                                      child: Text(
                                        '${coupon!['code']} applied · Remove',
                                      ),
                                    ),
                                  const SizedBox(height: 16),
                                  TextField(
                                    controller: note,
                                    maxLines: 2,
                                    decoration: const InputDecoration(
                                      labelText: 'Delivery note (optional)',
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                  amountLine('Products', subtotal),
                                  amountLine('Delivery', shippingCost),
                                  if (discount > 0)
                                    amountLine('Coupon savings', -discount),
                                  amountLine(
                                    'Estimated total',
                                    subtotal + shippingCost - discount,
                                    bold: true,
                                  ),
                                  const Text(
                                    'Final taxes and total are confirmed by the server before payment.',
                                  ),
                                ],
                              ),
                            ),
                            panel(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  heading(
                                    'Pay with your wallet',
                                    'Available balance: ${money(balance['available'])}',
                                  ),
                                  const Text(
                                    'First we reserve your items and create your order. You then confirm the exact total before the wallet is charged.',
                                  ),
                                  const SizedBox(height: 20),
                                  if (addresses.isEmpty || shipping.isEmpty)
                                    const Text(
                                      'Add an address and select a delivery method to continue.',
                                    )
                                  else
                                    ActionButton(
                                      label: 'Create order & review payment',
                                      icon: Icons.lock_outline,
                                      action: () async {
                                        final result = record(
                                          await widget.api.request(
                                            'POST',
                                            'shop/checkout',
                                            body: {
                                              'address': addressId,
                                              'shipping_method': shippingId,
                                              'coupon':
                                                  coupon?['is_valid'] == true
                                                  ? coupon!['code']
                                                  : '',
                                              'note': note.text.trim(),
                                            },
                                          ),
                                        );
                                        widget.onChanged();
                                        setState(() => order = result);
                                      },
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
        ),
      ),
    ),
  );
  Widget _confirmation() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      OrderDetails(
        api: widget.api,
        number: '${order!['number']}',
        onChanged: widget.onChanged,
        showCheckoutProgress: true,
      ),
    ],
  );
}

class OrderDetails extends StatefulWidget {
  const OrderDetails({
    super.key,
    required this.api,
    required this.number,
    required this.onChanged,
    this.showCheckoutProgress = false,
  });
  final StoreApi api;
  final String number;
  final VoidCallback onChanged;
  final bool showCheckoutProgress;
  @override
  State<OrderDetails> createState() => _OrderDetailsState();
}

class _OrderDetailsState extends State<OrderDetails> {
  @override
  Widget build(BuildContext context) => LiveView(
    load: () => widget.api.request('GET', 'shop/orders/${widget.number}'),
    builder: (data, refresh) {
      final order = record(data);
      final address = record(order['shipping_address']);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.showCheckoutProgress)
            CheckoutSteps(active: order['status'] == 'pending' ? 1 : 2),
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StatusBadge(
                  label: '${order['status_label']}',
                  status: '${order['status']}',
                ),
                heading(
                  'Order summary',
                  '${order['number']} · Placed ${day(order['placed_at'])}',
                ),
                ...rows(order['items']).map(
                  (i) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${i['name']} × ${i['quantity']}'),
                    subtitle: Text(
                      '${i['seller'] ?? 'The Edit'} · ${i['sku']}',
                    ),
                    trailing: Text(money(i['line_total'])),
                  ),
                ),
                const Divider(),
                amountLine('Subtotal', order['subtotal']),
                amountLine('Delivery', order['shipping_total']),
                amountLine('Tax', order['tax_total']),
                if (numeric(order['coupon_discount']) > 0)
                  amountLine(
                    'Coupon discount',
                    -numeric(order['coupon_discount']),
                  ),
                amountLine('Total', order['total'], bold: true),
              ],
            ),
          ),
          if (order['status'] == 'pending')
            panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  heading('Complete your payment'),
                  const Text(
                    'Your order stays pending until payment succeeds. Your wallet is debited once, and your club rewards update automatically.',
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      ActionButton(
                        label: 'Pay ${money(order['total'])}',
                        icon: Icons.account_balance_wallet_outlined,
                        action: () async {
                          await widget.api.request(
                            'POST',
                            'shop/orders/${widget.number}/pay',
                          );
                          widget.onChanged();
                          refresh();
                          if (context.mounted) {
                            notify(
                              context,
                              'Payment confirmed. Thank you for your order!',
                            );
                          }
                        },
                      ),
                      OutlinedButton(
                        onPressed: () async {
                          final yes = await showDialog<bool>(
                            context: context,
                            builder: (_) => AlertDialog(
                              title: const Text('Cancel this order?'),
                              content: const Text(
                                'Your reserved items will be returned to stock.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: const Text('Keep order'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: const Text('Cancel order'),
                                ),
                              ],
                            ),
                          );
                          if (yes != true) return;
                          try {
                            await widget.api.request(
                              'POST',
                              'shop/orders/${widget.number}/cancel',
                            );
                            widget.onChanged();
                            refresh();
                          } catch (e) {
                            if (context.mounted) notify(context, e);
                          }
                        },
                        child: const Text('Cancel unpaid order'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          if (order['status'] == 'paid')
            panel(
              const ListTile(
                leading: Icon(Icons.check_circle, color: Colors.green),
                title: Text('Payment received'),
                subtitle: Text(
                  'We are preparing your order. Your club progress reflects this purchase.',
                ),
              ),
            ),
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading('Delivery'),
                Text(
                  '${address['full_name'] ?? ''}\n${address['line1'] ?? ''} ${address['line2'] ?? ''}\n${address['city'] ?? ''}, ${address['postal_code'] ?? ''}\n${address['phone'] ?? ''}',
                ),
                Text('${order['shipping_method'] ?? ''}'),
                if ('${order['tracking_number'] ?? ''}'.isNotEmpty)
                  Text(
                    'Tracking: ${order['carrier']} ${order['tracking_number']}',
                  ),
              ],
            ),
          ),
          heading('Order timeline'),
          ...rows(order['history']).map(
            (h) => ListTile(
              leading: const Icon(Icons.check_circle_outline),
              title: Text('${h['status_label']}'),
              subtitle: Text('${h['note']}\n${day(h['at'])}'),
            ),
          ),
          if (order['invoice'] != null)
            ActionButton(
              label: 'View invoice ${order['invoice']}',
              icon: Icons.receipt_long_outlined,
              action: () async {
                final invoice = record(
                  await widget.api.request(
                    'GET',
                    'shop/orders/${widget.number}/invoice',
                  ),
                );
                if (!context.mounted) return;
                await showDialog<void>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: Text('Invoice ${invoice['number']}'),
                    content: SizedBox(
                      width: 450,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Issued ${day(invoice['issued_at'])}'),
                          Text('${invoice['notes'] ?? ''}'),
                          amountLine('Order total', order['total'], bold: true),
                        ],
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      );
    },
  );
}

class _OrderPreview extends StatelessWidget {
  const _OrderPreview({required this.order, required this.onTap});
  final Map<String, dynamic> order;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${order['number']}',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            StatusBadge(
              label: '${order['status_label']}',
              status: '${order['status']}',
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                '${day(order['placed_at'])} · ${rows(order['items']).length} '
                '${rows(order['items']).length == 1 ? 'item' : 'items'}',
                style: const TextStyle(fontSize: 12, color: EditDesign.muted),
              ),
            ),
            Text(
              money(order['total']),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.arrow_forward, size: 16),
          ],
        ),
      ],
    ),
  );
}

class AccountScreen extends StatefulWidget {
  const AccountScreen({
    super.key,
    required this.api,
    required this.initialSection,
    required this.onSignOut,
    required this.onChanged,
    required this.onProduct,
  });
  final StoreApi api;
  final String initialSection;
  final VoidCallback onSignOut, onChanged;
  final ValueChanged<String> onProduct;
  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  late String section = widget.initialSection;
  static const sections = {
    'profile': 'My account',
    'orders': 'Orders',
    'addresses': 'Addresses',
    'wishlist': 'Wishlist',
    'club': 'The Edit Club',
    'wallet': 'Wallet',
    'notifications': 'Updates',
    'support': 'Customer care',
    'security': 'Security & devices',
    'reviews': 'My reviews',
    'wallet-history': 'Wallet receipts',
    'rewards': 'Clubs & leaderboard',
  };
  @override
  void didUpdateWidget(covariant AccountScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSection != widget.initialSection) {
      section = widget.initialSection;
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final navigation = EditNavigation(
      title: 'Your account',
      items: sections,
      selected: section,
      onSelected: (value) => setState(() => section = value),
      trailing: TextButton.icon(
        onPressed: widget.onSignOut,
        icon: const Icon(Icons.logout, size: 17),
        label: const Text('Sign out'),
      ),
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (section != 'club' && section != 'wallet')
          PageIntro(
            eyebrow: 'Your personal space',
            title: sections[section] ?? 'My account',
            description: switch (section) {
              'orders' => 'From the first click to your front door. Keep track of every good find.',
              'club' => 'Good company, thoughtful rewards. Make more of your membership.',
              'wallet' =>
                'Your balance, your movements. Everything in one clear view.',
              'support' =>
                'A little help, whenever you need it. We are here for you.',
              'wishlist' => 'A place for the things you love. Come back when the moment is right.',
              'addresses' =>
                'Your favourite destinations, ready for your next delivery.',
              'notifications' =>
                'The latest on your orders, your membership and your account.',
              _ => 'Your details, your favourites and the little things that make it yours.',
            },
            icon: EditNavigation.iconFor(section),
          ),
        KeyedSubtree(
          key: ValueKey(section),
          child: switch (section) {
            'orders' => _orders(),
            'addresses' => _addresses(),
            'wishlist' => _wishlist(),
            'club' => ClubScreen(api: widget.api),
            'wallet' => WalletScreen(api: widget.api),
            'notifications' => NotificationCenter(api: widget.api),
            'security' => SecurityCenter(
              api: widget.api,
              onSessionChanged: widget.onSignOut,
            ),
            'reviews' => MyReviews(api: widget.api),
            'wallet-history' => WalletHistory(api: widget.api),
            'rewards' => RewardsExplorer(api: widget.api),
            'support' => SupportScreen(api: widget.api),
            _ => _profile(),
          },
        ),
      ],
    );
    if (wide) {
      // Keep the account menu available while long histories scroll independently.
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1340),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 32, 0, 32),
                child: navigation,
              ),
              Expanded(
                child: SingleChildScrollView(
                  key: ValueKey('account-$section'),
                  padding: const EdgeInsets.all(32),
                  child: content,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return SingleChildScrollView(
      key: ValueKey('account-$section'),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [navigation, content],
      ),
    );
  }

  Widget _profile() => LiveView(
    load: () => widget.api.request('GET', 'users/me'),
    builder: (data, refresh) {
      final user = record(data), profile = record(data['profile']);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(
                  radius: 32,
                  child: Icon(Icons.person_outline, size: 36),
                ),
                heading(
                  '${profile['display_name']?.toString().isNotEmpty == true ? profile['display_name'] : 'Good to see you.'}',
                  '${user['email'] ?? ''}',
                ),
                Text('Member since ${day(user['date_joined'])}'),
                const SizedBox(height: 20),
                ActionButton(
                  label: 'Edit profile',
                  icon: Icons.edit_outlined,
                  action: () async {
                    await showDialog<void>(
                      context: context,
                      builder: (_) => EntryDialog(
                        title: 'Your profile',
                        fields: {
                          for (final k in [
                            'display_name',
                            'bio',
                            'locale',
                            'timezone',
                          ])
                            k: '${profile[k] ?? ''}',
                        },
                        labels: const {
                          'display_name': 'Display name',
                          'bio': 'A little about you',
                          'locale': 'Locale (en-us)',
                          'timezone': 'Time zone (UTC)',
                        },
                        optional: const {'bio'},
                        submit: (v) async {
                          await widget.api.request(
                            'PATCH',
                            'users/me/profile',
                            body: v,
                          );
                        },
                      ),
                    );
                    refresh();
                  },
                ),
              ],
            ),
          ),
          AdaptiveCards(
            minWidth: 320,
            children: [
              for (final entry in {
                'orders': 'Track your purchases',
                'club': 'See your rewards',
                'addresses': 'Manage delivery details',
                'support': 'Get a little help',
              }.entries)
                SizedBox(
                  child: InkWell(
                    onTap: () => setState(() => section = entry.key),
                    child: panel(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sections[entry.key]!,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(entry.value),
                          const SizedBox(height: 12),
                          const Icon(Icons.arrow_forward),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      );
    },
  );
  Widget _addresses() => LiveView(
    load: widget.api.addresses,
    builder: (data, refresh) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FilledButton.icon(
          onPressed: () async {
            await editAddress(context, widget.api);
            refresh();
          },
          icon: const Icon(Icons.add),
          label: const Text('Add address'),
        ),
        const SizedBox(height: 18),
        ...rows(data).map(
          (a) => panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${a['label']}${a['is_default'] == true ? ' · Default' : ''}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                ),
                Text(
                  '${a['full_name']}\n${a['line1']} ${a['line2']}\n${a['city']}, ${a['postal_code']}, ${a['country']}\n${a['phone']}',
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: () async {
                        await editAddress(context, widget.api, address: a);
                        refresh();
                      },
                      child: const Text('Edit'),
                    ),
                    if (a['is_default'] != true)
                      ActionButton(
                        label: 'Make default',
                        action: () async {
                          await widget.api.request(
                            'PUT',
                            'shop/addresses/${a['id']}/default',
                          );
                          refresh();
                        },
                      ),
                    ActionButton(
                      label: 'Delete',
                      secondary: true,
                      icon: Icons.delete_outline,
                      action: () async {
                        await widget.api.request(
                          'DELETE',
                          'shop/addresses/${a['id']}',
                        );
                        refresh();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
  Widget _orders() => LiveView(
    load: widget.api.orders,
    builder: (data, refresh) => rows(data).isEmpty
        ? empty(
            'No orders yet',
            'Your purchases will appear here once you check out.',
          )
        : Column(
            children: rows(data)
                .map(
                  (o) => panel(
                    _OrderPreview(
                      order: o,
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => Scaffold(
                              appBar: AppBar(
                                title: Text('Order ${o['number']}'),
                              ),
                              body: SingleChildScrollView(
                                padding: const EdgeInsets.all(24),
                                child: OrderDetails(
                                  api: widget.api,
                                  number: '${o['number']}',
                                  onChanged: widget.onChanged,
                                ),
                              ),
                            ),
                          ),
                        );
                        refresh();
                      },
                    ),
                  ),
                )
                .toList(),
          ),
  );
  Widget _wishlist() => LiveView(
    load: () => widget.api.request('GET', 'shop/favourites'),
    builder: (data, refresh) => rows(data).isEmpty
        ? empty(
            'A place for your favourites',
            'Tap the heart on any product to save it here.',
          )
        : LayoutBuilder(
            builder: (context, c) => Wrap(
              spacing: 16,
              runSpacing: 16,
              children: rows(data)
                  .map(
                    (p) => SizedBox(
                      width:
                          (c.maxWidth -
                              16 *
                                  ((c.maxWidth > 900
                                          ? 3
                                          : c.maxWidth > 560
                                          ? 2
                                          : 1) -
                                      1)) /
                          (c.maxWidth > 900
                              ? 3
                              : c.maxWidth > 560
                              ? 2
                              : 1),
                      child: panel(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InkWell(
                              onTap: () => widget.onProduct('${p['slug']}'),
                              child: AspectRatio(
                                aspectRatio: 1,
                                child: photo(
                                  '${p['image']}',
                                  size: double.infinity,
                                ),
                              ),
                            ),
                            heading('${p['name']}'),
                            Text(money(p['price'])),
                            FilledButton(
                              onPressed: () => widget.onProduct('${p['slug']}'),
                              child: const Text('Choose options'),
                            ),
                            ActionButton(
                              label: 'Remove',
                              secondary: true,
                              icon: Icons.favorite,
                              action: () async {
                                await widget.api.likeProduct(
                                  '${p['slug']}',
                                  false,
                                );
                                refresh();
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
  );
}

class ClubScreen extends StatelessWidget {
  const ClubScreen({super.key, required this.api});
  final StoreApi api;
  @override
  Widget build(BuildContext context) => LiveView(
    load: () async {
      final club = await api.request('GET', 'club/clubs/the-edit-club');
      dynamic member;
      try {
        member = await api.request('GET', 'club/me');
      } on StoreApiException catch (e) {
        if (e.statusCode != 404) rethrow;
      }
      final active = member is Map && member['status'] == 'active';
      return [
        club,
        member,
        if (active) await api.request('GET', 'club/missions') else [],
        if (active) await api.request('GET', 'club/awards') else [],
      ];
    },
    builder: (data, refresh) {
      final club = record(data[0]), member = record(data[1]);
      final active = member['status'] == 'active';
      final level = record(member['level']),
          next = record(member['next_level']);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF203D35), Color(0xFF365C4E)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.stars, size: 48, color: Color(0xFFD8E9BB)),
                const SizedBox(height: 16),
                Text(
                  '${club['name']}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 38,
                    fontFamily: 'Edit Serif',
                    fontWeight: FontWeight.w400,
                  ),
                ),
                Text(
                  '${club['description']}',
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 24),
                if (active) ...[
                  Text(
                    '${level['name'] ?? 'Member'} · ${member['xp']} XP',
                    style: const TextStyle(color: Colors.white, fontSize: 24),
                  ),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      minHeight: 8,
                      value: numeric(member['progress']).clamp(0, 1),
                      color: const Color(0xFFD8E9BB),
                      backgroundColor: Colors.white24,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    next.isEmpty
                        ? 'You have reached the highest level.'
                        : '${member['xp_to_next']} XP to ${next['name']}',
                    style: const TextStyle(color: Colors.white),
                  ),
                ] else
                  ActionButton(
                    label: member.isEmpty
                        ? 'Join the club'
                        : 'Rejoin & keep your progress',
                    icon: Icons.stars_outlined,
                    action: () async {
                      await api.request(
                        'POST',
                        'club/join',
                        body: {'slug': 'the-edit-club'},
                      );
                      refresh();
                    },
                  ),
              ],
            ),
          ),
          heading('Every level brings a little more'),
          AdaptiveCards(
            children: rows(club['levels'])
                .map(
                  (l) => SizedBox(
                    child: panel(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            level['id'] == l['id']
                                ? Icons.workspace_premium
                                : Icons.stars_outlined,
                            size: 40,
                          ),
                          heading('${l['name']}', '${l['xp_required']} XP'),
                          Text('${l['perks']}'),
                          if (level['id'] == l['id'])
                            const StatusBadge(
                              label: 'Your current level',
                              status: 'active',
                            ),
                        ],
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          if (active) ...[
            heading(
              'Your missions',
              'Progress updates automatically when you sign in, shop and review. There is nothing to claim manually.',
            ),
            ...rows(data[2]).map(
              (m) => panel(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        m['completed'] == true
                            ? Icons.check_circle
                            : Icons.flag_outlined,
                      ),
                      title: Text('${m['title']}'),
                      subtitle: Text('${m['description']}'),
                      trailing: Text('+${m['xp']} XP'),
                    ),
                    LinearProgressIndicator(
                      value: m['completed'] == true
                          ? 1
                          : (numeric(m['count']) /
                                    (numeric(m['target_count']) == 0
                                        ? 1
                                        : numeric(m['target_count'])))
                                .clamp(0, 1),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      m['completed'] == true
                          ? 'Completed'
                          : '${m['count']} of ${m['target_count']} · ${m['repeat'] == 'every_time' ? 'each purchase or event' : m['repeat']}',
                    ),
                  ],
                ),
              ),
            ),
            heading('Your reward history'),
            if (rows(data[3]).isEmpty)
              const Text('Your first reward is just around the corner.'),
            ...rows(data[3]).map(
              (a) => panel(
                ListTile(
                  leading: const Icon(Icons.bolt),
                  title: Text('${a['reason']}'),
                  subtitle: Text(day(a['created_at'])),
                  trailing: Text('+${a['xp']} XP'),
                ),
              ),
            ),
            TextButton(
              onPressed: () async {
                final yes = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Leave The Edit Club?'),
                    content: const Text(
                      'Your points and history are kept so you can return later.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Stay a member'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Leave club'),
                      ),
                    ],
                  ),
                );
                if (yes == true) {
                  try {
                    await api.request('POST', 'club/leave');
                    refresh();
                  } catch (e) {
                    if (context.mounted) notify(context, e);
                  }
                }
              },
              child: const Text('Manage membership · Leave club'),
            ),
          ],
        ],
      );
    },
  );
}

class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key, required this.api});
  final StoreApi api;
  @override
  Widget build(BuildContext context) => LiveView(
    load: () async => [
      await api.request('GET', 'wallet/balance'),
      await api.request('GET', 'wallet/entries'),
      await api.request('GET', 'wallet/methods'),
    ],
    builder: (data, refresh) {
      final balance = record(data[0]);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                colors: [EditDesign.ink, Color(0xFF365C4E)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.account_balance_wallet_outlined,
                      color: Color(0xFFD8E9BB),
                      size: 22,
                    ),
                    SizedBox(width: 12),
                    Text(
                      'YOUR EDIT WALLET',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                        letterSpacing: 1.8,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                const Text(
                  'Ready for your next find.',
                  style: TextStyle(
                    fontFamily: 'Edit Serif',
                    fontSize: 28,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 16),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    money(balance['available']),
                    style: const TextStyle(
                      fontSize: 38,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Available to spend · demo funds',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          MetricStrip(
            values: {
              'Settled balance': money(balance['settled']),
              'Incoming · awaiting confirmation': money(balance['incoming']),
              'Reserved for outgoing requests': money(balance['outgoing']),
            },
          ),
          const SizedBox(height: 12),
          GatewayDeposits(api: api),
          heading('Add funds'),
          const Text(
            'Deposits remain pending until confirmed by the payment provider or an operator. This demo never treats a request as settled money.',
          ),
          const SizedBox(height: 18),
          ...rows(data[2])
              .where(
                (m) =>
                    (m['directions'] as List? ?? []).contains('credit') &&
                    rows(m['currencies']).any((c) => c['currency'] == 'IRR'),
              )
              .map(
                (m) => panel(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${m['name']}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${m['description']}\n${m['instructions']}',
                        style: const TextStyle(
                          color: EditDesign.muted,
                          height: 1.6,
                        ),
                      ),
                      const SizedBox(height: 18),
                      ActionButton(
                        label: 'Request deposit',
                        action: () async {
                          await showDialog<void>(
                            context: context,
                            builder: (_) => EntryDialog(
                              title: 'Add funds · ${m['name']}',
                              fields: const {
                                'amount': '',
                                'external_reference': '',
                              },
                              labels: const {
                                'amount': 'Amount in toman',
                                'external_reference':
                                    'Bank / payment reference (optional)',
                              },
                              optional: const {'external_reference'},
                              submitLabel: 'Submit request',
                              submit: (v) async {
                                final amount = double.tryParse(v['amount']!);
                                if (amount == null || amount <= 0) {
                                  throw const FormatException(
                                    'Enter a positive amount.',
                                  );
                                }
                                await api.request(
                                  'POST',
                                  'wallet/deposits',
                                  body: {
                                    'amount': '${amount * 10}',
                                    'currency': 'IRR',
                                    'method': m['code'],
                                    'reference':
                                        'storefront-${DateTime.now().microsecondsSinceEpoch}',
                                    'external_reference':
                                        v['external_reference'],
                                    'description':
                                        'Storefront wallet deposit request',
                                  },
                                );
                              },
                            ),
                          );
                          refresh();
                        },
                      ),
                    ],
                  ),
                ),
              ),
          heading('Wallet activity'),
          ...rows(data[1]).map(
            (e) => panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: EditDesign.sage,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          e['direction'] == 'credit'
                              ? Icons.south_west
                              : Icons.north_east,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${e['description']?.toString().isNotEmpty == true ? e['description'] : '${e['kind']}'.replaceAll('_', ' ')}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${day(e['created_at'])}${e['payment_method_name'] == null ? '' : ' · ${e['payment_method_name']}'}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: EditDesign.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 16,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      StatusBadge(
                        label: e['status'] == 'done'
                            ? 'Completed'
                            : '${e['status']}',
                        status: '${e['status']}',
                      ),
                      Text(
                        money(e['signed_amount']),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  ...rows(e['charges'])
                      .map((c) => amountLine('${c['label']}', c['amount'])),
                  if (e['status'] == 'pending')
                    ActionButton(
                      label: 'Cancel request',
                      secondary: true,
                      icon: Icons.close,
                      action: () async {
                        await api.request(
                          'POST',
                          'wallet/entries/${e['id']}/cancel',
                          body: {'reason': 'Cancelled from the storefront'},
                        );
                        refresh();
                      },
                    ),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );
}

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key, required this.api});
  final StoreApi api;
  @override
  Widget build(BuildContext context) => LiveView(
    load: () => api.request('GET', 'support'),
    builder: (data, refresh) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ActionButton(
          label: 'Start a conversation',
          icon: Icons.chat_bubble_outline,
          action: () async {
            await showDialog<void>(
              context: context,
              builder: (_) => EntryDialog(
                title: 'How can we help?',
                fields: const {'subject': '', 'body': ''},
                labels: const {
                  'subject': 'Subject',
                  'body': 'Tell us a little more',
                },
                submitLabel: 'Send message',
                submit: (v) async {
                  await api.request(
                    'POST',
                    'support',
                    body: {...v, 'kind': 'ticket'},
                  );
                },
              ),
            );
            refresh();
          },
        ),
        const SizedBox(height: 20),
        if (rows(data).isEmpty)
          empty(
            'We are here to help',
            'Start a conversation about delivery, your order or our collection.',
          ),
        ...rows(data).map(
          (t) => panel(
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.chat_bubble_outline),
              title: Text('${t['subject']}'),
              subtitle: Text('${t['reference']} · ${t['status']}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => ConversationScreen(api: api, ticket: t),
                  ),
                );
                refresh();
              },
            ),
          ),
        ),
      ],
    ),
  );
}

class ConversationScreen extends StatefulWidget {
  const ConversationScreen({
    super.key,
    required this.api,
    required this.ticket,
  });
  final StoreApi api;
  final Map<String, dynamic> ticket;
  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  final message = TextEditingController();
  final uploads = <String>[];
  DateTime lastTyping = DateTime.fromMillisecondsSinceEpoch(0);
  @override
  void dispose() {
    message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LiveUpdates(
    api: widget.api,
    service: 'support',
    ticket: '${widget.ticket['id']}',
    builder: (revision, liveStatus, typing) => Scaffold(
      appBar: AppBar(
        title: Text(
          '${widget.ticket['subject']?.toString().isNotEmpty == true ? widget.ticket['subject'] : 'Conversation'}',
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: LiveView(
              key: ValueKey(revision),
              load: () async => [
                await widget.api.request(
                  'GET',
                  'support/${widget.ticket['id']}',
                ),
                await widget.api.request(
                  'GET',
                  'support/${widget.ticket['id']}/messages',
                ),
                await widget.api.request('GET', 'users/me'),
              ],
              builder: (data, refresh) {
                final ticket = record(data[0]);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      typing == null || typing == data[2]['username']
                          ? liveStatus
                          : '$typing is typing…',
                      style: const TextStyle(color: EditDesign.muted),
                    ),
                    Wrap(
                      spacing: 12,
                      children: [
                        ActionButton(
                          label: 'Mark read',
                          secondary: true,
                          action: () async {
                            await widget.api.request(
                              'POST',
                              'support/${ticket['id']}/read',
                            );
                            refresh();
                          },
                        ),
                        ActionButton(
                          label: 'Mark unread',
                          secondary: true,
                          action: () async {
                            await widget.api.request(
                              'POST',
                              'support/${ticket['id']}/unread',
                            );
                            if (context.mounted) Navigator.pop(context);
                          },
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          StatusBadge(
                            label: '${ticket['status']}',
                            status: '${ticket['status']}',
                          ),
                          Text(
                            '${ticket['reference']}',
                            style: const TextStyle(
                              color: EditDesign.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ...rows(data[1]).map(
                      (m) => panel(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${m['author'] is Map ? (m['author']['display_name'] ?? m['author']['username'] ?? 'Member') : 'Member'}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              m['deleted'] == true
                                  ? 'This message was retracted.'
                                  : '${m['body']}',
                            ),
                            for (final attachment in rows(m['attachments']))
                              TextButton.icon(
                                icon: const Icon(Icons.attach_file),
                                label: Text('${attachment['name']}'),
                                onPressed: () => launchUrl(
                                  Uri.parse(StoreApi.baseUrl)
                                      .resolve('${attachment['url']}'),
                                  webOnlyWindowName: '_blank',
                                ),
                              ),
                            if (m['kind'] != 'system' &&
                                record(m['author'])['id'] == data[2]['id'] &&
                                m['deleted'] != true)
                              Wrap(
                                spacing: 8,
                                children: [
                                  TextButton(
                                    onPressed: () async {
                                      await showDialog<void>(
                                        context: context,
                                        builder: (_) => EntryDialog(
                                          title: 'Edit message',
                                          fields: {'body': '${m['body']}'},
                                          submit: (v) async {
                                            await widget.api.request(
                                              'PATCH',
                                              'support/messages/${m['id']}',
                                              body: v,
                                            );
                                          },
                                        ),
                                      );
                                      refresh();
                                    },
                                    child: const Text('Edit'),
                                  ),
                                  ActionButton(
                                    label: 'Retract',
                                    secondary: true,
                                    icon: Icons.undo,
                                    action: () async {
                                      await widget.api.request(
                                        'DELETE',
                                        'support/messages/${m['id']}',
                                      );
                                      refresh();
                                    },
                                  ),
                                ],
                              ),
                            Text(
                              day(m['created_at']),
                              style: const TextStyle(color: Colors.black54),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (data[2]['is_staff'] == true &&
                        ['ticket', 'chat'].contains(ticket['kind']))
                      TicketControls(
                        api: widget.api,
                        ticket: record(ticket),
                        refresh: refresh,
                      ),
                    TextField(
                      controller: message,
                      onChanged: (_) {
                        if (DateTime.now().difference(lastTyping).inSeconds <
                            3) {
                          return;
                        }
                        lastTyping = DateTime.now();
                        widget.api
                            .request(
                              'POST',
                              'support/${ticket['id']}/typing',
                              body: {'typing': true},
                            )
                            .catchError((_) => <String, dynamic>{});
                      },
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Your message',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        ActionButton(
                          label: 'Send reply',
                          icon: Icons.send_outlined,
                          action: () async {
                            if (message.text.trim().isEmpty &&
                                uploads.isEmpty) {
                              return;
                            }
                            await widget.api.request(
                              'POST',
                              'support/${ticket['id']}/messages',
                              body: {
                                'body': message.text.trim(),
                                'upload_ids': uploads,
                              },
                            );
                            message.clear();
                            setState(() => uploads.clear());
                            refresh();
                          },
                        ),
                        if (![
                          'channel',
                          'group',
                          'direct',
                        ].contains(ticket['kind']))
                          ActionButton(
                            label: ticket['status'] == 'closed'
                                ? 'Reopen conversation'
                                : 'Close conversation',
                            action: () async {
                              await widget.api.request(
                                'POST',
                                'support/${ticket['id']}/${ticket['status'] == 'closed' ? 'reopen' : 'close'}',
                              );
                              refresh();
                            },
                          ),
                        ActionButton(
                          label: uploads.isEmpty
                              ? 'Attach a file'
                              : '${uploads.length} attached · Add more',
                          icon: Icons.attach_file,
                          action: () async {
                            final file = await FilePicker.pickFile();
                            if (file == null) return;
                            final upload = record(
                              await widget.api.upload(
                                'support/uploads',
                                file.name,
                                await file.readAsBytes(),
                              ),
                            );
                            setState(() => uploads.add('${upload['id']}'));
                          },
                        ),
                        if (['channel', 'group'].contains(ticket['kind']))
                          ActionButton(
                            label: 'Leave room',
                            secondary: true,
                            icon: Icons.exit_to_app,
                            action: () async {
                              await widget.api.request(
                                'POST',
                                'support/${ticket['id']}/leave',
                              );
                              if (context.mounted) Navigator.pop(context);
                            },
                          ),
                        if (data[2]['is_staff'] == true &&
                            ['chat', 'ticket'].contains(ticket['kind']))
                          ActionButton(
                            label: 'Internal note',
                            icon: Icons.note_add_outlined,
                            action: () async {
                              await showDialog<void>(
                                context: context,
                                builder: (_) => EntryDialog(
                                  title: 'Staff-only internal note',
                                  fields: const {'body': ''},
                                  submit: (v) async {
                                    await widget.api.request(
                                      'POST',
                                      'support/${ticket['id']}/notes',
                                      body: v,
                                    );
                                  },
                                ),
                              );
                              refresh();
                            },
                          ),
                        if (record(ticket['client'])['id'] == data[2]['id'] &&
                            ['closed', 'resolved'].contains(ticket['status']) &&
                            ['chat', 'ticket'].contains(ticket['kind']))
                          ActionButton(
                            label: 'Rate this conversation',
                            icon: Icons.star_outline,
                            action: () async {
                              await showDialog<void>(
                                context: context,
                                builder: (_) => EntryDialog(
                                  title: 'How did we do?',
                                  fields: const {'rating': '5', 'comment': ''},
                                  labels: const {
                                    'rating': 'Rating (1–5)',
                                    'comment': 'Your feedback (optional)',
                                  },
                                  optional: const {'comment'},
                                  submit: (v) async {
                                    await widget.api.request(
                                      'POST',
                                      'support/${ticket['id']}/rating',
                                      body: {
                                        'score': int.parse(v['rating']!),
                                        'comment': v['comment'],
                                      },
                                    );
                                  },
                                ),
                              );
                              refresh();
                            },
                          ),
                        OutlinedButton(
                          onPressed: refresh,
                          child: const Text('Refresh replies'),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}

class AuthDialog extends StatefulWidget {
  const AuthDialog({super.key, required this.api});
  final StoreApi api;
  @override
  State<AuthDialog> createState() => _AuthDialogState();
}

class _AuthDialogState extends State<AuthDialog>
    with DialogFeedback<AuthDialog> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController(), password = TextEditingController();
  bool signup = false;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(signup ? 'Make yourself at home' : 'Welcome back'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ?dialogError,
              Text(
                signup
                    ? 'Create your account to save favourites, shop and join The Edit Club.'
                    : 'Your favourites, purchases and rewards are waiting.',
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.username],
                decoration: const InputDecoration(
                  labelText: 'Email address',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v == null || !v.contains('@')
                    ? 'Enter a valid email address.'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: password,
                obscureText: true,
                autofillHints: [
                  signup ? AutofillHints.newPassword : AutofillHints.password,
                ],
                decoration: const InputDecoration(
                  labelText: 'Password',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v == null || v.length < 8
                    ? 'Use at least 8 characters.'
                    : null,
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => setState(() {
                  signup = !signup;
                  dialogErrorMessage = null;
                }),
                child: Text(
                  signup
                      ? 'Already a member? Sign in'
                      : 'New here? Create an account',
                ),
              ),
              if (!signup)
                TextButton(
                  onPressed: () {
                    email.text = 'shopper@example.test';
                    password.text = 'demo-pass-123';
                  },
                  child: const Text('Use the demo shopper account'),
                ),
              if (!signup)
                TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => PasswordRecovery(api: widget.api),
                  ),
                  child: const Text('Forgot password?'),
                ),
              const Divider(),
              TextButton(
                onPressed: () async {
                  final result = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlternativeSignIn(api: widget.api),
                  );
                  if (context.mounted && result == true) {
                    Navigator.pop(context, true);
                  }
                },
                child: const Text('Email, SMS or magic link'),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      ActionButton(
        onError: reportError,
        label: signup ? 'Create account' : 'Sign in',
        action: () async {
          if (!form.currentState!.validate()) return;
          if (signup) {
            await widget.api.request(
              'POST',
              'auth/password/signup',
              body: {
                'identifier': email.text.trim(),
                'email': email.text.trim(),
                'password': password.text,
              },
            );
          }
          final result = await widget.api.login(
            email.text.trim(),
            password.text,
          );
          if (!context.mounted) return;
          if (!await finishLogin(context, widget.api, result)) return;
          if (context.mounted) Navigator.pop(context, true);
        },
      ),
    ],
  );
}

/// Completes the shared package login handshake without discarding a 2FA ticket.
Future<bool> finishLogin(
  BuildContext context,
  StoreApi api,
  Map<String, dynamic> result,
) async {
  if (result['requires_second_factor'] == true) {
    final completed = await showDialog<bool>(
      context: context,
      builder: (_) => SecondFactorDialog(api: api, result: result),
    );
    return completed == true;
  }
  await api.acceptCredentials(result);
  return api.token != null;
}

class SecondFactorDialog extends StatefulWidget {
  const SecondFactorDialog({
    super.key,
    required this.api,
    required this.result,
  });
  final StoreApi api;
  final Map<String, dynamic> result;
  @override
  State<SecondFactorDialog> createState() => _SecondFactorDialogState();
}

class _SecondFactorDialogState extends State<SecondFactorDialog>
    with DialogFeedback<SecondFactorDialog> {
  final code = TextEditingController();
  late String method = (widget.result['methods'] as List? ?? ['totp']).first
      .toString();
  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('One more step'),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ?dialogError,
          DropdownButtonFormField<String>(
            initialValue: method,
            items: (widget.result['methods'] as List? ?? ['totp'])
                .map((m) => DropdownMenuItem(value: '$m', child: Text('$m')))
                .toList(),
            onChanged: (m) {
              if (m != null) setState(() => method = m);
            },
          ),
          if (['sms', 'email'].contains(method))
            ActionButton(
              onError: reportError,
              label: 'Send verification code',
              action: () async {
                await widget.api.request(
                  'POST',
                  'auth/2fa/challenge',
                  body: {
                    'login_ticket': widget.result['login_ticket'],
                    'method': method,
                  },
                );
                if (context.mounted) {
                  notify(context, 'Code sent to your local demo inbox.');
                }
              },
            ),
          TextField(
            controller: code,
            decoration: const InputDecoration(
              labelText: 'Authenticator, delivered or recovery code',
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      ActionButton(
        onError: reportError,
        label: 'Verify & sign in',
        action: () async {
          final data = await widget.api.request(
            'POST',
            'auth/2fa/verify',
            body: {
              'login_ticket': widget.result['login_ticket'],
              'method': method,
              'code': code.text.trim(),
            },
          );
          await widget.api.acceptCredentials(data);
          if (context.mounted) Navigator.pop(context, true);
        },
      ),
    ],
  );
}

class AlternativeSignIn extends StatefulWidget {
  const AlternativeSignIn({super.key, required this.api});
  final StoreApi api;
  @override
  State<AlternativeSignIn> createState() => _AlternativeSignInState();
}

class _AlternativeSignInState extends State<AlternativeSignIn>
    with DialogFeedback<AlternativeSignIn> {
  String method = 'email-code', intent = 'login';
  String? ticket;
  final destination = TextEditingController(text: 'shopper@example.test'),
      code = TextEditingController();
  @override
  void dispose() {
    destination.dispose();
    code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Sign in your way'),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ?dialogError,
            DropdownButtonFormField<String>(
              initialValue: method,
              decoration: const InputDecoration(labelText: 'Sign-in method'),
              items: const [
                DropdownMenuItem(
                  value: 'email-code',
                  child: Text('Email code'),
                ),
                DropdownMenuItem(value: 'sms-code', child: Text('SMS code')),
                DropdownMenuItem(
                  value: 'magic-link',
                  child: Text('Magic link'),
                ),
              ],
              onChanged: (m) {
                if (m != null) {
                  setState(() {
                    method = m;
                    ticket = null;
                    destination.text = m == 'sms-code'
                        ? '+10000000000'
                        : 'shopper@example.test';
                  });
                }
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: intent,
              decoration: const InputDecoration(labelText: 'Account action'),
              items: const [
                DropdownMenuItem(value: 'login', child: Text('Sign in')),
                DropdownMenuItem(
                  value: 'signup',
                  child: Text('Create account'),
                ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => intent = v);
              },
            ),
            const SizedBox(height: 16),
            TextField(
              controller: destination,
              decoration: InputDecoration(
                labelText: method == 'sms-code'
                    ? 'Phone number'
                    : 'Email address',
              ),
            ),
            const SizedBox(height: 16),
            ActionButton(
              onError: reportError,
              label: 'Send code or link',
              action: () async {
                final data = record(
                  await widget.api.request(
                    'POST',
                    'auth/$method/$intent/start',
                    body: {
                      method == 'sms-code' ? 'phone' : 'email': destination.text
                          .trim(),
                    },
                  ),
                );
                setState(() => ticket = '${data['ticket'] ?? ''}');
              },
            ),
            if (ticket != null) ...[
              const SizedBox(height: 16),
              TextField(
                controller: code,
                decoration: InputDecoration(
                  labelText: method == 'magic-link'
                      ? 'Token from the delivered link'
                      : 'Verification code',
                ),
              ),
              LiveView(
                load: () => widget.api.request('GET', 'demo/inbox'),
                builder: (data, refresh) => Column(
                  children: [
                    TextButton(
                      onPressed: refresh,
                      child: const Text('Refresh demo inbox'),
                    ),
                    for (final m
                        in rows(data['messages'])
                            .where(
                              (m) =>
                                  m['destination'] == destination.text.trim(),
                            )
                            .take(3))
                      ListTile(
                        title: Text('${m['subject']}'),
                        subtitle: SelectableText('${m['body']}'),
                        onTap: () {
                          final text = '${m['body']}';
                          final url = RegExp(r'https?://\S+')
                              .firstMatch(text)
                              ?.group(0);
                          if (method == 'magic-link' && url != null) {
                            code.text =
                                Uri.tryParse(url)?.queryParameters['token'] ??
                                url;
                          } else {
                            code.text =
                                RegExp(r'\b\d{6}\b')
                                    .firstMatch(text)
                                    ?.group(0) ??
                                '';
                          }
                        },
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      if (ticket != null)
        ActionButton(
          onError: reportError,
          label: 'Verify & continue',
          action: () async {
            final data = record(
              await widget.api.request(
                'POST',
                method == 'magic-link'
                    ? 'auth/magic-link/verify'
                    : 'auth/$method/$intent/verify',
                body: method == 'magic-link'
                    ? {'token': code.text.trim()}
                    : {'ticket': ticket, 'code': code.text.trim()},
              ),
            );
            if (!context.mounted) return;
            final success = await finishLogin(context, widget.api, data);
            if (context.mounted && success) Navigator.pop(context, true);
          },
        ),
    ],
  );
}
