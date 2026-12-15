import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'data/store_api.dart';
import 'design/store_design.dart';
import 'models/store_product.dart';
import 'screens/commerce.dart';
import 'screens/package_workspace.dart';
import 'screens/feature_pages.dart';
import 'screens/catalogue_search.dart';
import 'platform/browser_bridge.dart';

void main() {
  configureBrowserRouting();
  runApp(const StorefrontApp());
}

class StorefrontApp extends StatelessWidget {
  const StorefrontApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'The Edit — Storefront Demo',
    debugShowCheckedModeBanner: false,
    theme: EditDesign.theme,
    home: const StoreShell(),
    onGenerateRoute: (settings) {
      final uri = Uri.parse(settings.name ?? '/');
      if (uri.pathSegments.length == 2 && uri.pathSegments.first == 'stories') {
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('The Edit Journal')),
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ContentBrowser(
                api: StoreApi(),
                initialPage: uri.pathSegments[1],
                preview: uri.queryParameters['preview'],
              ),
            ),
          ),
        );
      }
      return null;
    },
  );
}

class StoreShell extends StatefulWidget {
  const StoreShell({super.key});

  @override
  State<StoreShell> createState() => _StoreShellState();
}

class _StoreShellState extends State<StoreShell> {
  final StoreApi _api = StoreApi();
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _likedProducts = {};
  List<StoreProduct> _products = [];
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _cartItems = [];
  String? _selectedCategory;
  String _page = 'store';
  String _search = '';
  String _sort = 'popular';
  final ScrollController _catalogScroll = ScrollController();
  final GlobalKey _catalogKey = GlobalKey();
  String? _apiError;
  bool _loading = true;
  bool _signedIn = false;

  @override
  void initState() {
    super.initState();
    // A hosted gateway return carries an entry id only. Its status query
    // parameter is untrusted; the result screen always reloads our ledger.
    if (Uri.base.queryParameters['entry'] != null) _page = 'gateway-result';
    _loadStore();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    await _api.restoreSession();
    if (_api.token == null) return;
    try {
      await _api.request('GET', 'users/me');
      if (!mounted) return;
      setState(() => _signedIn = true);
      await _loadCart();
      await _loadLikes();
    } catch (_) {
      await _api.signOut();
    }
  }

  void _sessionChanged() {
    if (!mounted) return;
    setState(() => _signedIn = _api.token != null);
    if (_api.token != null) {
      _loadCart();
      _loadLikes();
    }
  }

  Future<bool> _ensureLogin() async => _signedIn || await _openLogin();

  @override
  void dispose() {
    _searchController.dispose();
    _catalogScroll.dispose();
    super.dispose();
  }

  Future<void> _loadStore() async {
    setState(() => _loading = true);
    try {
      final values = await Future.wait([
        _api.products(
          search: _search,
          category: _selectedCategory,
          sort: _sort,
        ),
        _api.categories(),
      ]);
      final rows = values[0];
      setState(() {
        _products = rows.map(StoreProduct.fromJson).toList();
        _categories = _flattenCategories(values[1]);
        _apiError = null;
        _loading = false;
      });
    } catch (error) {
      setState(() {
        _products = _previewProducts
            .where(
              (product) =>
                  _selectedCategory == null ||
                  product.category == _selectedCategory,
            )
            .where(
              (product) =>
                  _search.isEmpty ||
                  '${product.name} ${product.summary}'.toLowerCase().contains(
                    _search.toLowerCase(),
                  ),
            )
            .toList();
        _categories = const [
          {'name': 'Electronics', 'slug': 'electronics'},
          {'name': 'Fashion', 'slug': 'fashion'},
          {'name': 'Home & Living', 'slug': 'home'},
        ];
        _apiError = error.toString();
        _loading = false;
      });
    }
  }

  List<Map<String, dynamic>> _flattenCategories(
    List<Map<String, dynamic>> source,
  ) {
    final result = <Map<String, dynamic>>[];
    void visit(Map<String, dynamic> category) {
      result.add(category);
      final children = category['children'];
      if (children is List) {
        for (final child in children.whereType<Map>()) {
          visit(Map<String, dynamic>.from(child));
        }
      }
    }

    for (final category in source) {
      visit(category);
    }
    return result;
  }

  Future<void> _selectPage(String page) async {
    setState(() => _page = page);
    if (page == 'cart' && _api.token != null) await _loadCart();
  }

  Future<void> _loadCart() async {
    try {
      final cart = await _api.cart();
      final items = cart['items'];
      if (items is List) {
        setState(
          () => _cartItems = items
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList(),
        );
      }
    } catch (error) {
      _showMessage('$error');
    }
  }

  Future<void> _addToCart(StoreProduct product) async {
    await _showProduct(product);
  }

  Future<bool> _openLogin() async {
    final success =
        await showDialog<bool>(
          context: context,
          builder: (context) => AuthDialog(api: _api),
        ) ??
        false;
    if (success) {
      setState(() => _signedIn = true);
      await _loadCart();
      await _loadLikes();
      _showMessage('Welcome to The Edit');
    }
    return success;
  }

  Future<void> _loadLikes() async {
    try {
      final favourites = rows(await _api.request('GET', 'shop/favourites'));
      if (!mounted) return;
      setState(() {
        _likedProducts
          ..clear()
          ..addAll(favourites.map((p) => '${p['slug']}'));
      });
    } catch (_) {
      /* A wishlist failure must not discard a valid signed-in session. */
    }
  }

  Future<void> _toggleLike(StoreProduct product) async {
    if (!_signedIn && !await _openLogin()) return;
    final wasLiked = _likedProducts.contains(product.slug);
    try {
      await _api.likeProduct(product.slug, !wasLiked);
      setState(() {
        if (wasLiked) {
          _likedProducts.remove(product.slug);
        } else {
          _likedProducts.add(product.slug);
        }
      });
    } catch (error) {
      _showMessage('$error');
    }
  }

  Future<void> _checkout() async {
    if (!await _ensureLogin() || !mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CheckoutScreen(api: _api, onChanged: _loadCart),
      ),
    );
    await _loadCart();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 1050;
    return Scaffold(
      appBar: _buildHeader(compact),
      body: _page == 'gateway-result'
          ? (_signedIn
                ? SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: GatewayReturnStatus(
                      api: _api,
                      entry: Uri.base.queryParameters['entry']!,
                    ),
                  )
                : _AccountGate(onSignIn: _openLogin))
          : _page == 'features'
          ? PackageWorkspace(api: _api, onSessionChanged: _sessionChanged)
          : [
              'club',
              'orders',
              'wallet',
              'notifications',
              'support',
              'profile',
              'addresses',
              'wishlist',
            ].contains(_page)
          ? (_signedIn
                ? AccountScreen(
                    api: _api,
                    initialSection: _page,
                    onChanged: _loadCart,
                    onProduct: (slug) async {
                      await _openProductSlug(slug);
                    },
                    onSignOut: () async {
                      await _api.signOut();
                      if (!mounted) return;
                      setState(() {
                        _signedIn = false;
                        _cartItems = [];
                        _page = 'store';
                        _likedProducts.clear();
                      });
                    },
                  )
                : _AccountGate(onSignIn: _openLogin))
          : _page == 'discover'
          ? SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: CatalogueExplorer(api: _api),
            )
          : _page == 'journal'
          ? SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ContentBrowser(api: _api),
            )
          : _page == 'cart'
          ? (_signedIn
                ? ShoppingBag(
                    key: ValueKey(_cartItems.toString()),
                    api: _api,
                    onChanged: _loadCart,
                    onCheckout: _checkout,
                    onShop: () => _selectPage('store'),
                  )
                : _AccountGate(onSignIn: _openLogin, bag: true))
          : _buildStore(compact),
    );
  }

  PreferredSizeWidget _buildHeader(bool compact) => AppBar(
    toolbarHeight: 82,
    bottom: PreferredSize(
      preferredSize: const Size.fromHeight(28),
      child: Container(
        height: 28,
        width: double.infinity,
        color: EditDesign.ink,
        alignment: Alignment.center,
        child: Text(
          compact ? 'THOUGHTFULLY CHOSEN. MADE FOR EVERYDAY.' : 'THE EVERYDAY EDIT     /     INDEPENDENT MAKERS     /     THOUGHTFULLY CHOSEN',
          style: const TextStyle(
            fontSize: 9,
            letterSpacing: 1.5,
            color: Colors.white,
          ),
        ),
      ),
    ),
    titleSpacing: 0,
    title: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          InkWell(
            onTap: () => _selectPage('store'),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFF254D43),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.spa_rounded, color: Colors.white),
                ),
                if (!compact) ...[
                  const SizedBox(width: 11),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'THE EDIT',
                        style: TextStyle(
                          fontSize: 15,
                          letterSpacing: 2.4,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'CURATED FOR EVERYDAY',
                        style: TextStyle(
                          fontSize: 9,
                          letterSpacing: 1.5,
                          color: Color(0xFF777B74),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          SizedBox(width: compact ? 8 : 32),
          if (!compact)
            Expanded(
              child: Container(
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE7E8E2)),
                ),
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (value) {
                    _search = value;
                    _selectPage('store');
                    _loadStore();
                  },
                  decoration: const InputDecoration(
                    hintText: 'Search products, brands, or categories',
                    prefixIcon: Icon(Icons.search_rounded),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 13),
                  ),
                ),
              ),
            ),
          if (!compact) const SizedBox(width: 24),
          TextButton(
            onPressed: () => _selectPage('store'),
            child: const Text('Shop'),
          ),
          TextButton(
            onPressed: () => _selectPage('club'),
            child: Text(compact ? 'Club' : 'The Edit Club'),
          ),
          PopupMenuButton<String>(
            tooltip: 'Explore & manage',
            icon: const Icon(Icons.apps_outlined),
            onSelected: (page) => _selectPage(page),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'features',
                child: Text('Store tools & integrations'),
              ),
              PopupMenuItem(
                value: 'discover',
                child: Text('Brands, makers & collections'),
              ),
              PopupMenuItem(value: 'journal', child: Text('The Edit Journal')),
              PopupMenuItem(value: 'profile', child: Text('My account')),
              PopupMenuItem(value: 'support', child: Text('Customer care')),
            ],
          ),
          IconButton(
            tooltip: 'Shopping bag',
            onPressed: () => _selectPage('cart'),
            icon: Badge(
              isLabelVisible: _cartItems.isNotEmpty,
              label: Text('${_cartItems.length}'),
              child: const Icon(Icons.shopping_bag_outlined),
            ),
          ),
          const SizedBox(width: 8),
          if (!compact)
            FilledButton.tonalIcon(
              onPressed: _signedIn ? () => _selectPage('profile') : _openLogin,
              icon: Icon(
                _signedIn ? Icons.person_outline : Icons.login_rounded,
                size: 18,
              ),
              label: Text(_signedIn ? 'My account' : 'Sign in'),
            ),
        ],
      ),
    ),
  );

  Widget _buildStore(bool compact) => RefreshIndicator(
    onRefresh: _loadStore,
    child: ListView(
      controller: _catalogScroll,
      padding: EdgeInsets.symmetric(
        horizontal: compact
            ? 20
            : (MediaQuery.sizeOf(context).width > 1440
                  ? (MediaQuery.sizeOf(context).width - 1344) / 2
                  : 48),
        vertical: 18,
      ),
      children: [
        if (_apiError != null) _ConnectionBanner(message: _apiError!),
        _HeroPanel(compact: compact, onExplore: () => _scrollToProducts()),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 26),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: EditDesign.line)),
          ),
          child: LayoutBuilder(
            builder: (context, c) {
              final columns = c.maxWidth > 1000 ? 4 : 2;
              const benefits = [
                ListTileBenefit(
                  Icons.local_shipping_outlined,
                  'Considered delivery',
                  'Tracked from our door to yours',
                ),
                ListTileBenefit(
                  Icons.verified_outlined,
                  'Made to last',
                  'Quality from independent makers',
                ),
                ListTileBenefit(
                  Icons.replay,
                  'Easy returns',
                  'A little peace of mind',
                ),
                ListTileBenefit(
                  Icons.stars_outlined,
                  'More with membership',
                  'Earn rewards with The Edit Club',
                ),
              ];
              return Wrap(
                spacing: 20,
                runSpacing: 24,
                children: [
                  for (final benefit in benefits)
                    SizedBox(
                      width: (c.maxWidth - (columns - 1) * 20) / columns,
                      child: benefit,
                    ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 34),
        SizedBox(key: _catalogKey),
        _sectionHeading(
          'Shop the edit',
          'Useful things, thoughtfully chosen',
          trailing: Text('${_products.length} considered essentials'),
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 16,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: compact ? 240 : 360,
              child: TextField(
                controller: compact ? _searchController : null,
                textInputAction: TextInputAction.search,
                onSubmitted: (value) {
                  _search = value;
                  _loadStore();
                },
                decoration: InputDecoration(
                  labelText: 'Search the collection',
                  prefixIcon: const Icon(Icons.search),
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      _searchController.clear();
                      _search = '';
                      _loadStore();
                    },
                    icon: const Icon(Icons.close),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 190,
              child: DropdownButtonFormField<String>(
                initialValue: _sort,
                decoration: const InputDecoration(
                  labelText: 'Sort by',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'popular', child: Text('Most loved')),
                  DropdownMenuItem(
                    value: 'newest',
                    child: Text('New arrivals'),
                  ),
                  DropdownMenuItem(
                    value: 'price_low',
                    child: Text('Price: low to high'),
                  ),
                  DropdownMenuItem(
                    value: 'price_high',
                    child: Text('Price: high to low'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    _sort = value;
                    _loadStore();
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.tune),
            label: const Text('All filters & makers'),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => CatalogueSearch(api: _api),
                ),
              );
              _sessionChanged();
            },
          ),
        ),
        _CategoryRow(
          categories: _categories,
          selected: _selectedCategory,
          onSelected: (slug) {
            setState(() => _selectedCategory = slug);
            _loadStore();
          },
        ),
        const SizedBox(height: 24),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth > 1120
                ? 4
                : constraints.maxWidth > 850
                ? 3
                : constraints.maxWidth > 540
                ? 2
                : 1;
            return _loading
                ? const Padding(
                    padding: EdgeInsets.all(64),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : _products.isEmpty
                ? const _EmptyState()
                : GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _products.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 20,
                      mainAxisSpacing: 24,
                      childAspectRatio: compact ? .72 : .70,
                    ),
                    itemBuilder: (context, index) {
                      final product = _products[index];
                      return ProductCard(
                        product: product,
                        liked: _likedProducts.contains(product.slug),
                        onTap: () => _showProduct(product),
                        onAdd: () => _addToCart(product),
                        onLike: () => _toggleLike(product),
                      );
                    },
                  );
          },
        ),
        const SizedBox(height: 36),
        Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: const Color(0xFF254D43),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Wrap(
            spacing: 36,
            runSpacing: 20,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Icon(
                Icons.stars_rounded,
                color: Color(0xFFD5E7BA),
                size: 54,
              ),
              SizedBox(
                width: compact ? MediaQuery.sizeOf(context).width - 104 : 620,
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Good taste deserves good company.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 27,
                        fontFamily: 'Edit Serif',
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Join The Edit Club. Collect points, reach new levels, discover your next favourite.',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              FilledButton.tonal(
                onPressed: () => _selectPage('club'),
                child: const Text('Discover the club'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 36),
        _Footer(
          onFeatures: () => _selectPage('features'),
          onApi: _openApiDocs,
          onAccount: () => _selectPage('profile'),
          onClub: () => _selectPage('club'),
          onSupport: () => _selectPage('support'),
        ),
      ],
    ),
  );

  Widget _sectionHeading(String title, String subtitle, {Widget? trailing}) =>
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 32,
                    fontFamily: 'Edit Serif',
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF1F2824),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: const TextStyle(color: Color(0xFF777B74)),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      );

  void _scrollToProducts() {
    if (_catalogKey.currentContext != null) {
      Scrollable.ensureVisible(
        _catalogKey.currentContext!,
        duration: const Duration(milliseconds: 450),
      );
    }
  }

  Future<void> _showProduct(StoreProduct product) =>
      _openProductSlug(product.slug);

  Future<void> _openProductSlug(String slug) async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => ProductScreen(
          api: _api,
          slug: slug,
          ensureLogin: _ensureLogin,
          onCartChanged: _loadCart,
        ),
      ),
    );
    if (result == 'cart') await _selectPage('cart');
  }

  Future<void> _openApiDocs() async {
    await launchUrl(
      Uri.parse('${StoreApi.baseUrl}/api/docs'),
      webOnlyWindowName: '_blank',
    );
  }
}

class _AccountGate extends StatelessWidget {
  const _AccountGate({required this.onSignIn, this.bag = false});
  final VoidCallback onSignIn;
  final bool bag;
  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 32,
                  child: Icon(
                    bag ? Icons.shopping_bag_outlined : Icons.person_outline,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'YOUR EDIT',
                  style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 2,
                    color: EditDesign.muted,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  bag
                      ? 'Your good finds, together.'
                      : 'A little more, just for you.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Edit Serif',
                    fontSize: 32,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  bag
                      ? 'Sign in to review your bag and pick up where you left off.'
                      : 'Track your orders, save your favourites and make the most of The Edit Club.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.7,
                    color: EditDesign.muted,
                  ),
                ),
                const SizedBox(height: 28),
                FilledButton.icon(
                  onPressed: onSignIn,
                  icon: const Icon(Icons.arrow_forward, size: 18),
                  label: const Text('Sign in or create an account'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _HeroPanel extends StatelessWidget {
  const _HeroPanel({required this.compact, required this.onExplore});
  final bool compact;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final stacked = c.maxWidth < 760;
      final copy = Padding(
        padding: EdgeInsets.all(stacked ? 28 : 48),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Eyebrow('THE EVERYDAY COLLECTION / VOL. 01'),
            SizedBox(height: stacked ? 24 : 36),
            Text(
              'Good things,\nwell chosen.',
              style: TextStyle(
                fontFamily: 'Edit Serif',
                fontSize: stacked ? 44 : (c.maxWidth < 1100 ? 54 : 66),
                height: 1.02,
                letterSpacing: -2.4,
                color: EditDesign.ink,
              ),
            ),
            const SizedBox(height: 24),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 360),
              child: Text(
                'Beautifully useful. Thoughtfully made. Objects for the moments that make up your every day.',
                style: TextStyle(
                  fontSize: 15,
                  height: 1.7,
                  color: EditDesign.muted,
                ),
              ),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: onExplore,
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              label: const Text('Explore the collection'),
            ),
            const SizedBox(height: 28),
            const Text(
              'A considered collection. A little less ordinary.',
              style: TextStyle(fontSize: 11, color: EditDesign.muted),
            ),
          ],
        ),
      );
      final visual = SizedBox(
        height: stacked ? 250 : 480,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              'https://images.unsplash.com/photo-1490481651871-ab68de25d43d?auto=format&fit=crop&w=1000&q=85',
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const ColoredBox(
                color: Color(0xFFD8DFD0),
                child: Icon(
                  Icons.spa_outlined,
                  size: 90,
                  color: EditDesign.ink,
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 20,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .94),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'THE ART OF EVERYDAY',
                            style: TextStyle(
                              fontSize: 9,
                              letterSpacing: 1.8,
                              fontWeight: FontWeight.w700,
                              color: EditDesign.muted,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text(
                            'Less, but better.',
                            style: TextStyle(
                              fontFamily: 'Edit Serif',
                              fontSize: 22,
                              color: EditDesign.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.north_east, color: EditDesign.ink),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
      return ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: ColoredBox(
          color: const Color(0xFFEEEFE7),
          child: stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [copy, visual],
                )
              : Row(
                  children: [
                    Expanded(child: copy),
                    Expanded(child: visual),
                  ],
                ),
        ),
      );
    },
  );
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.categories,
    required this.selected,
    required this.onSelected,
  });

  final List<Map<String, dynamic>> categories;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        _CategoryChip(
          label: 'All items',
          selected: selected == null,
          onTap: () => onSelected(null),
        ),
        for (final category in categories)
          _CategoryChip(
            label: '${category['name'] ?? category['slug'] ?? 'Category'}',
            selected: selected == category['slug'],
            onTap: () => onSelected('${category['slug']}'),
          ),
      ],
    ),
  );
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 10),
    child: ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: const Color(0xFFDCE9E1),
      backgroundColor: Colors.white,
      side: BorderSide(
        color: selected ? const Color(0xFFB4CABB) : const Color(0xFFE7E8E2),
      ),
      labelStyle: TextStyle(
        color: selected ? const Color(0xFF254D43) : const Color(0xFF585E59),
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      showCheckmark: false,
    ),
  );
}

class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.liked,
    required this.onTap,
    required this.onAdd,
    required this.onLike,
  });

  final StoreProduct product;
  final bool liked;
  final VoidCallback onTap;
  final VoidCallback onAdd;
  final VoidCallback onLike;

  @override
  Widget build(BuildContext context) => HoverSurface(
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(22),
                    ),
                    child: _ProductImage(
                      image: product.image,
                      slug: product.slug,
                    ),
                  ),
                  if (product.featured)
                    const Positioned(
                      left: 12,
                      top: 12,
                      child: _TagPill('STAFF PICK'),
                    ),
                  Positioned(
                    right: 10,
                    top: 9,
                    child: IconButton.filledTonal(
                      visualDensity: VisualDensity.compact,
                      tooltip: liked
                          ? 'Remove from wishlist'
                          : 'Save to wishlist',
                      onPressed: onLike,
                      icon: Icon(
                        liked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: liked
                            ? const Color(0xFFB95446)
                            : const Color(0xFF3B4D43),
                      ),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: .92),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 13, 15, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.brand?.toUpperCase() ??
                        product.categoryName.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 10,
                      letterSpacing: 1.5,
                      color: Color(0xFF82877F),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    product.summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: Color(0xFF777B74),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _price(product.price),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      IconButton.filled(
                        tooltip: 'Add to bag',
                        onPressed: onAdd,
                        icon: const Icon(Icons.add_rounded),
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFF254D43),
                          foregroundColor: Colors.white,
                          minimumSize: const Size(38, 38),
                        ),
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
  );
}

class _ProductImage extends StatelessWidget {
  const _ProductImage({required this.image, required this.slug});

  final String? image;
  final String slug;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      color: const Color(0xFFE5E9E1),
      child: Icon(
        _productIcon(slug),
        size: 72,
        color: const Color(0xFF254D43).withValues(alpha: .62),
      ),
    );
    if (image == null || image!.isEmpty) return fallback;
    return Image.network(
      image!,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

class FeatureGallery extends StatelessWidget {
  const FeatureGallery({required this.onOpenApi, super.key});

  final VoidCallback onOpenApi;

  static const features = <_FeatureInfo>[
    _FeatureInfo(
      'Foundation',
      Icons.foundation_rounded,
      'Versioned Django Ninja APIs, environment-aware settings, health checks, response envelopes, OpenAPI, admin, migrations, tests, and CI.',
      'Always installed',
      '/api/health/live',
    ),
    _FeatureInfo(
      'Accounts',
      Icons.person_outline_rounded,
      'A shared account model, profile data, account endpoints, and admin screens used by every authentication method.',
      'Always installed',
      '/api/v1/users/me',
    ),
    _FeatureInfo(
      'Login methods',
      Icons.key_rounded,
      'Password, email code, SMS code, and single-use magic links converge on a common credential flow.',
      'All four enabled',
      '/api/v1/auth/password/login',
    ),
    _FeatureInfo(
      'Second factors',
      Icons.verified_user_outlined,
      'TOTP, SMS, email, and one-time recovery codes can be enrolled and verified.',
      'All four enabled',
      '/api/v1/auth/2fa/methods',
    ),
    _FeatureInfo(
      'Token modes',
      Icons.token_rounded,
      'Sliding tokens, server-side sessions, and rotating refresh-token families are installed together; one mode issues credentials at a time.',
      'All stored; rotation active',
      '/api/v1/auth/token/refresh',
    ),
    _FeatureInfo(
      'Social OAuth',
      Icons.hub_outlined,
      'Google, Apple, Microsoft, and GitHub sign-in routes with state protection, provider validation, and account linking.',
      'All routes enabled; needs real provider keys',
      '/api/v1/oauth',
    ),
    _FeatureInfo(
      'Shop',
      Icons.storefront_outlined,
      'Catalogue, category attributes, variants, sellers, discounts, search, reviews, likes, cart, addresses, shipping, coupons, orders, invoices, and payments.',
      'Enabled and connected',
      '/api/v1/shop/products',
    ),
    _FeatureInfo(
      'CMS',
      Icons.article_outlined,
      'Typed content fields, translations, shared sections, menus, drafts, publishing, preview links, and editor-focused admin.',
      'Enabled',
      '/api/v1/cms',
    ),
    _FeatureInfo(
      'Notifications',
      Icons.notifications_none_rounded,
      'Stored notification history, read/unread state, counts, and a live WebSocket feed.',
      'Enabled; in-memory local broker',
      '/api/v1/notifications',
    ),
    _FeatureInfo(
      'Support',
      Icons.support_agent_rounded,
      'Ticket conversations, queues, assignments, staff-only notes, attachments, chat, and support WebSockets.',
      'Enabled',
      '/api/v1/support',
    ),
    _FeatureInfo(
      'Wallet',
      Icons.account_balance_wallet_outlined,
      'Ledger-derived balances, deposits, withdrawals, transfers, payment methods, fees, and gateway integrations.',
      'Enabled; fake demo payment secrets',
      '/api/v1/wallet',
    ),
    _FeatureInfo(
      'Clubs',
      Icons.groups_2_outlined,
      'Membership, missions, events, awards, and a leaderboard backed by account activity.',
      'Enabled',
      '/api/v1/club',
    ),
    _FeatureInfo(
      'Files',
      Icons.attach_file_rounded,
      'Upload and download flows using local filesystem storage for this demo.',
      'Enabled',
      '/api/v1/files',
    ),
    _FeatureInfo(
      'Webhooks',
      Icons.webhook_rounded,
      'Endpoint registration, signed delivery, retry schedules, and delivery history.',
      'Enabled; run the delivery command to send',
      '/api/v1/webhooks',
    ),
    _FeatureInfo(
      'Feature flags',
      Icons.flag_outlined,
      'Global feature switches, per-account overrides, and percentage rollouts.',
      'Enabled',
      '/api/v1/flags',
    ),
    _FeatureInfo(
      'GraphQL, gRPC, and WebSockets',
      Icons.device_hub_outlined,
      'The generated project includes GraphQL schemas, a gRPC server, and WebSockets for live features.',
      'GraphQL and gRPC enabled',
      '/graphql',
    ),
  ];

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(36, 34, 36, 54),
    children: [
      const _Eyebrow('PYTHON PACKAGE SHOWCASE'),
      const SizedBox(height: 12),
      const Text(
        'One package. A lot of working parts.',
        style: TextStyle(
          fontSize: 36,
          fontWeight: FontWeight.w800,
          letterSpacing: -1,
        ),
      ),
      const SizedBox(height: 10),
      const Text(
        'This gallery documents every capability generated by django-ninja-starter and shows which options this demo selected.',
        style: TextStyle(fontSize: 15, color: Color(0xFF687068)),
      ),
      const SizedBox(height: 18),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          _StatusPill(connected: true, label: 'Package v2.2.1'),
          const _StatusPill(connected: true, label: 'All feature apps enabled'),
          const _StatusPill(
            connected: true,
            label: 'IRR stored / toman displayed',
          ),
        ],
      ),
      const SizedBox(height: 26),
      LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth > 1250
              ? 4
              : constraints.maxWidth > 820
              ? 3
              : constraints.maxWidth > 540
              ? 2
              : 1;
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: features.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              childAspectRatio: columns == 1 ? 2.3 : 1.24,
            ),
            itemBuilder: (context, index) =>
                _FeatureCard(feature: features[index]),
          );
        },
      ),
      const SizedBox(height: 24),
      Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: const Color(0xFFE8E3D8),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Explore the generated API',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Swagger, ReDoc, GraphQL, and the complete feature reference are available locally.',
                  ),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: onOpenApi,
              icon: const Icon(Icons.open_in_new),
              label: const Text('API docs'),
            ),
          ],
        ),
      ),
    ],
  );
}

class _FeatureInfo {
  const _FeatureInfo(
    this.title,
    this.icon,
    this.description,
    this.status,
    this.path,
  );

  final String title;
  final IconData icon;
  final String description;
  final String status;
  final String path;
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({required this.feature});

  final _FeatureInfo feature;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(20),
    child: InkWell(
      onTap: () => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: Icon(feature.icon, color: const Color(0xFF254D43)),
          title: Text(feature.title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(feature.description),
              const SizedBox(height: 14),
              Text(
                'Demo status: ${feature.status}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              SelectableText(
                'API path: ${feature.path}',
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE9F0EA),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(feature.icon, color: const Color(0xFF254D43)),
                ),
                const Spacer(),
                const Icon(
                  Icons.arrow_outward_rounded,
                  size: 18,
                  color: Color(0xFF9AA198),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              feature.title,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: Text(
                feature.description,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.45,
                  color: Color(0xFF687068),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              feature.status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF416F5D),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.onFeatures,
    required this.onApi,
    required this.onAccount,
    required this.onClub,
    required this.onSupport,
  });
  final VoidCallback onFeatures, onApi, onAccount, onClub, onSupport;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 36),
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: EditDesign.line)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 80,
          runSpacing: 28,
          children: [
            const SizedBox(
              width: 300,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'THE EDIT',
                    style: TextStyle(
                      fontSize: 20,
                      letterSpacing: 3,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 16),
                  Text(
                    'A little less ordinary.',
                    style: TextStyle(fontFamily: 'Edit Serif', fontSize: 25),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Independent makers. Lasting quality. Everyday joy. A considered collection of things worth keeping.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.7,
                      color: EditDesign.muted,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _Eyebrow('MAKE YOURSELF AT HOME'),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: onAccount,
                  child: const Text('Your account'),
                ),
                TextButton(
                  onPressed: onClub,
                  child: const Text('The Edit Club'),
                ),
                TextButton(
                  onPressed: onSupport,
                  child: const Text('Customer care'),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _Eyebrow('BEHIND THE EDIT'),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: onFeatures,
                  child: const Text('Store tools & integrations'),
                ),
                TextButton(
                  onPressed: onApi,
                  child: const Text('Explore the API'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 32),
        const Divider(),
        const Wrap(
          spacing: 24,
          runSpacing: 10,
          children: [
            Text(
              '© 2026 The Edit · Storefront Demo',
              style: TextStyle(fontSize: 11, color: EditDesign.muted),
            ),
            Text(
              'Thoughtfully built with Flutter & Django Ninja.',
              style: TextStyle(fontSize: 11, color: EditDesign.muted),
            ),
          ],
        ),
      ],
    ),
  );
}

class _ConnectionBanner extends StatelessWidget {
  const _ConnectionBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF2DF),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        const Icon(
          Icons.cloud_off_outlined,
          size: 18,
          color: Color(0xFF946128),
        ),
        const SizedBox(width: 8),
        const Expanded(
          child: Text(
            'API offline — showing the preview catalogue. Start the Django backend to use live features.',
            style: TextStyle(fontSize: 12, color: Color(0xFF76552D)),
          ),
        ),
        Tooltip(
          message: message,
          child: const Icon(
            Icons.info_outline,
            size: 18,
            color: Color(0xFF946128),
          ),
        ),
      ],
    ),
  );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.connected, this.label});

  final bool connected;
  final String? label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: connected ? const Color(0xFFE4EEE7) : const Color(0xFFFFF2DF),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.circle,
          size: 8,
          color: connected ? const Color(0xFF438062) : const Color(0xFFC28B39),
        ),
        const SizedBox(width: 7),
        Text(
          label ?? (connected ? 'API connected' : 'Preview mode'),
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: const TextStyle(
      fontSize: 10,
      letterSpacing: 2.1,
      fontWeight: FontWeight.w800,
      color: Color(0xFF577267),
    ),
  );
}

class _TagPill extends StatelessWidget {
  const _TagPill(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .94),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 9,
        letterSpacing: 1,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState()
    : message = 'No products found. Try another category or search.';

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(48),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.inventory_2_outlined,
          size: 42,
          color: Color(0xFF8C958C),
        ),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFF777B74)),
        ),
      ],
    ),
  );
}

const _previewProducts = <StoreProduct>[
  StoreProduct(
    slug: 'featherbook-14',
    name: 'Featherbook 14',
    summary: 'A crisp display and quiet performance for work and travel.',
    category: 'electronics',
    categoryName: 'Electronics',
    price: 129900000,
    image: 'https://images.unsplash.com/photo-1496181133206-80ce9b88a853?auto=format&fit=crop&w=1000&q=85',
    brand: 'Northstar',
    rating: 4.9,
    ratingCount: 48,
    featured: true,
    inStock: true,
    tags: ['work-ready'],
  ),
  StoreProduct(
    slug: 'studio-headphones',
    name: 'Studio Headphones',
    summary: 'Comfortable over-ear headphones for focus and long journeys.',
    category: 'electronics',
    categoryName: 'Electronics',
    price: 24500000,
    image: 'https://images.unsplash.com/photo-1505740420928-5e560c06d30e?auto=format&fit=crop&w=1000&q=85',
    brand: 'Morrow',
    rating: 4.8,
    ratingCount: 32,
    featured: true,
    inStock: true,
    tags: ['bestseller'],
  ),
  StoreProduct(
    slug: 'field-watch',
    name: 'Field Watch',
    summary: 'A refined everyday watch with a comfortable woven strap.',
    category: 'electronics',
    categoryName: 'Electronics',
    price: 38900000,
    image: 'https://images.unsplash.com/photo-1523275335684-37898b6baf30?auto=format&fit=crop&w=1000&q=85',
    brand: 'Northstar',
    rating: 4.7,
    ratingCount: 19,
    featured: false,
    inStock: true,
    tags: ['new-arrival'],
  ),
  StoreProduct(
    slug: 'everyday-tee',
    name: 'Everyday Tee',
    summary:
        'A wardrobe staple with a smooth hand-feel and relaxed silhouette.',
    category: 'fashion',
    categoryName: 'Fashion',
    price: 8500000,
    image: 'https://images.unsplash.com/photo-1521572163474-6864f9cf17ab?auto=format&fit=crop&w=1000&q=85',
    brand: 'Forma',
    rating: 4.9,
    ratingCount: 73,
    featured: true,
    inStock: true,
    tags: ['bestseller'],
  ),
  StoreProduct(
    slug: 'weekend-tote',
    name: 'Weekend Tote',
    summary: 'A sturdy canvas tote for errands, books, and short trips.',
    category: 'fashion',
    categoryName: 'Fashion',
    price: 11200000,
    image: 'https://images.unsplash.com/photo-1590874103328-eac38a683ce7?auto=format&fit=crop&w=1000&q=85',
    brand: 'Forma',
    rating: 4.6,
    ratingCount: 14,
    featured: false,
    inStock: true,
    tags: ['everyday'],
  ),
  StoreProduct(
    slug: 'ceramic-breakfast-set',
    name: 'Ceramic Breakfast Set',
    summary: 'A pair of durable ceramic pieces for slow mornings.',
    category: 'home',
    categoryName: 'Home & Living',
    price: 7600000,
    image: 'https://images.unsplash.com/photo-1490312278390-ab64016e0aa9?auto=format&fit=crop&w=1000&q=85',
    brand: 'Hearth & Home',
    rating: 4.8,
    ratingCount: 21,
    featured: true,
    inStock: true,
    tags: ['home-edit'],
  ),
  StoreProduct(
    slug: 'arc-desk-lamp',
    name: 'Arc Desk Lamp',
    summary: 'A compact desk lamp with a warm, adjustable glow.',
    category: 'home',
    categoryName: 'Home & Living',
    price: 11800000,
    image: 'https://images.unsplash.com/photo-1507473885765-e6ed057f782c?auto=format&fit=crop&w=1000&q=85',
    brand: 'Hearth & Home',
    rating: 4.5,
    ratingCount: 11,
    featured: false,
    inStock: true,
    tags: ['workspace'],
  ),
];

String _price(double irr) => '${_formatAmount((irr / 10).round())} Toman';

String _formatAmount(int amount) => amount.toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+(?!\d))'),
  (_) => ',',
);

IconData _productIcon(String slug) {
  if (slug.contains('laptop')) return Icons.laptop_mac_rounded;
  if (slug.contains('headphone')) return Icons.headphones_rounded;
  if (slug.contains('watch')) return Icons.watch_rounded;
  if (slug.contains('tee')) return Icons.checkroom_rounded;
  if (slug.contains('tote')) return Icons.shopping_bag_outlined;
  if (slug.contains('ceramic')) return Icons.coffee_outlined;
  if (slug.contains('lamp')) return Icons.light_outlined;
  return Icons.auto_awesome_mosaic_outlined;
}

class ListTileBenefit extends StatelessWidget {
  const ListTileBenefit(this.icon, this.title, this.subtitle, {super.key});
  final IconData icon;
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 22, color: EditDesign.ink),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11,
                height: 1.5,
                color: EditDesign.muted,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
