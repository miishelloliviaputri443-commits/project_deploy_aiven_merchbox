import 'package:flutter/material.dart';

import 'api.dart';

const _ink = Color(0xFF000000);
const _orange = Color(0xFFEE6C4D);
const _lightOrange = Color(0xFFFFC46B);
const _canvas = Color(0xFFF6F7F4);

void main() {
  runApp(const MerchBoxApp());
}

class MerchBoxApp extends StatelessWidget {
  const MerchBoxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MerchBox',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _orange,
          surface: Colors.white,
        ),
        scaffoldBackgroundColor: _canvas,
        appBarTheme: const AppBarTheme(
          backgroundColor: _canvas,
          foregroundColor: _ink,
          centerTitle: false,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFE9ECE8)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE1E6E1)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE1E6E1)),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: _orange,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ),
      home: const ShopScreen(),
    );
  }
}

class _RequestDialog extends StatefulWidget {
  const _RequestDialog();

  @override
  State<_RequestDialog> createState() => _RequestDialogState();
}

class _RequestDialogState extends State<_RequestDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Request barang'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        minLines: 3,
        maxLines: 6,
        maxLength: 3000,
        decoration: const InputDecoration(
          hintText: 'Tulis barang atau permintaanmu...',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('Kirim'),
        ),
      ],
    );
  }
}

class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  final MerchApi _api = MerchApi();
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _cart = [];
  Map<String, dynamic>? _user;
  final Map<int, int> _quantities = {};
  String _category = 'Semua';
  String _error = '';
  String _notice = '';
  bool _loading = true;
  bool _busy = false;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _errorMessage(Object error) {
    if (error is ApiException) return error.message;
    if (error is Exception) {
      return 'Tidak dapat terhubung ke server. Periksa URL API dan koneksi jaringan.';
    }
    return 'Terjadi kesalahan. Silakan coba lagi.';
  }

  Future<void> _initialize() async {
    await _api.restoreSession();
    if (!mounted) return;
    await _load();
  }

  Future<void> _load({bool showLoading = false}) async {
    if (showLoading && mounted) setState(() => _loading = true);
    try {
      final user = await _api.currentUser();
      final products = await _api.products();
      final cart = user != null && user['role'] != 'admin'
          ? await _api.cart()
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        _user = user;
        _products = products;
        _cart = cart;
        _error = '';
      });
      if (user?['role'] == 'admin') {
        if (!context.mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(builder: (_) => MakerScreen(api: _api)),
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = _errorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openAuth() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => AuthScreen(api: _api)),
    );
    await _load();
  }

  Future<void> _showAccount() async {
    if (_user == null) {
      await _openAuth();
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AccountScreen(
          user: _user!,
          onLogout: _logout,
          onOpenMaker: _user?['role'] == 'admin'
              ? () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MakerScreen(api: _api),
                  ),
                )
              : null,
        ),
      ),
    );
  }

  Future<String?> _logout() async {
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      if (_user?['role'] != 'admin') await _api.clearCart();
      await _api.logout();
      if (mounted) {
        setState(() {
          _user = null;
          _cart = [];
          _notice = 'Kamu sudah keluar.';
        });
      }
      return null;
    } catch (error) {
      final message = _errorMessage(error);
      if (mounted) setState(() => _error = message);
      return message;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addToCart(Map<String, dynamic> product) async {
    if (_user == null || _user?['role'] == 'admin') {
      await _openAuth();
      return;
    }
    final productId = _int(product['id']);
    final current = _cart.where((item) => _int(item['productId']) == productId);
    final quantity =
        (current.isEmpty ? 0 : _int(current.first['quantity'])) +
        (_quantities[productId] ?? 1);
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await _api.updateCart(productId, quantity);
      await _load();
      if (mounted) {
        setState(() => _notice = '${product['name']} masuk ke keranjang.');
      }
    } catch (error) {
      if (mounted) setState(() => _error = _errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeCartQuantity(int productId, int quantity) async {
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      if (quantity < 1) {
        await _api.removeCartItem(productId);
      } else {
        await _api.updateCart(productId, quantity);
      }
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = _errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _buyNow(Map<String, dynamic> product) async {
    if (_user == null || _user?['role'] == 'admin') {
      await _openAuth();
      return;
    }
    final productId = _int(product['id']);
    final quantity = _quantities[productId] ?? 1;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Konfirmasi Pembelian'),
        content: Text('Pesan ${product['name']} sebanyak $quantity?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Pesan'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final result = await _api.createOrder(
        productId: productId,
        quantity: quantity,
      );
      await _load();
      if (mounted) {
        setState(
          () => _notice = result['message'] as String? ?? 'Pesanan dibuat.',
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = _errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkout() async {
    if (_cart.isEmpty) return;
    setState(() {
      _busy = true;
      _error = '';
      _notice = '';
    });
    try {
      final result = await _api.createOrder(
        items: _cart
            .map(
              (item) => {
                'productId': _int(item['productId']),
                'quantity': _int(item['quantity']),
              },
            )
            .toList(),
      );
      await _load();
      if (mounted) {
        setState(
          () => _notice =
              result['message'] as String? ??
              'Pesanan berhasil dibuat. Terimakasih telah membeli produk kami.',
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = _errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestProduct() async {
    final message = await showDialog<String>(
      context: context,
      builder: (context) => const _RequestDialog(),
    );
    if (message == null || message.isEmpty) return;
    try {
      await _api.sendRequest(message);
      if (mounted) {
        setState(
          () => _notice = 'Permintaanmu sudah masuk ke notifikasi admin.',
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = _errorMessage(error));
    }
  }

  int get _cartCount =>
      _cart.fold(0, (total, item) => total + _int(item['quantity']));

  int get _cartTotal => _cart.fold(
    0,
    (total, item) => total + _int(item['price']) * _int(item['quantity']),
  );

  List<Map<String, dynamic>> get _visibleProducts {
    final query = _searchController.text.trim().toLowerCase();
    return _products.where((product) {
      final categoryMatches =
          _category == 'Semua' || product['category'] == _category;
      final text = [
        product['name'],
        product['category'],
        product['description'],
      ].whereType<String>().join(' ').toLowerCase();
      return categoryMatches && text.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const _Brand(),
        actions: [
          IconButton(
            tooltip: _user == null ? 'Login' : 'Akun',
            onPressed: _showAccount,
            icon: Icon(_user == null ? Icons.person_outline : Icons.person),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _tab == 0 ? _catalogBody() : _cartBody(),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() {
          _tab = index;
          _error = '';
          _notice = '';
        }),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront),
            label: 'Katalog',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _cartCount > 0,
              label: Text('$_cartCount'),
              child: const Icon(Icons.shopping_bag_outlined),
            ),
            selectedIcon: const Icon(Icons.shopping_bag),
            label: 'Keranjang',
          ),
        ],
      ),
    );
  }

  Widget _catalogBody() {
    final products = _visibleProducts;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        _messageBanner(),
        _heroBanner(),
        const SizedBox(height: 22),
        TextField(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Cari nama atau kategori barang',
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: ['Semua', 'Pin', 'Gantungan Kunci']
                .map(
                  (category) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(category),
                      selected: _category == category,
                      onSelected: (_) => setState(() => _category = category),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Produk tersedia',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800, color: _ink),
            ),
            Text(
              '${products.length} produk',
              style: const TextStyle(color: Colors.black54),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (products.isEmpty)
          _emptyCard(
            _products.isEmpty
                ? 'Belum ada produk yang dipublikasikan.'
                : 'Tidak ada produk yang cocok dengan pencarianmu.',
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = _productColumnCount(constraints.maxWidth);
              const spacing = 14.0;
              final cardWidth =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;
              return Wrap(
                spacing: spacing,
                children: products
                    .map(
                      (product) => SizedBox(
                        width: cardWidth,
                        child: _productCard(product),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        if (_user != null && _user?['role'] != 'admin') ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _requestProduct,
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Request barang ke admin'),
          ),
        ],
        if (_user?['role'] == 'admin')
          _emptyCard('Pengelolaan produk tersedia di website MerchBox.'),
      ],
    );
  }

  Widget _cartBody() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        Text(
          'Keranjang',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800, color: _ink),
        ),
        const SizedBox(height: 6),
        const Text('Pesananmu akan menunggu konfirmasi admin.'),
        const SizedBox(height: 16),
        if (_error.isNotEmpty) _errorCard(),
        if (_notice.isNotEmpty) _noticeCard(),
        if (_user == null)
          _emptyCard(
            'Login dulu untuk menyimpan keranjang dan membuat pesanan.',
            action: ElevatedButton(
              onPressed: _openAuth,
              child: const Text('Login atau buat akun'),
            ),
          )
        else if (_user?['role'] == 'admin')
          _emptyCard('Keranjang belanja hanya tersedia untuk akun pelanggan.')
        else if (_cart.isEmpty)
          _emptyCard(
            'Keranjangmu masih kosong. Yuk, cari merchandise favoritmu.',
            action: OutlinedButton(
              onPressed: () => setState(() => _tab = 0),
              child: const Text('Lihat katalog'),
            ),
          )
        else ...[
          ..._cart.map(_cartItem),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Total'),
                      Text(
                        _money(_cartTotal),
                        style: const TextStyle(
                          color: _orange,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _busy ? null : _checkout,
                      icon: const Icon(Icons.lock_outline),
                      label: Text(_busy ? 'Memproses...' : 'Buat pesanan'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _heroBanner() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: SizedBox(
        height: 210,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset('assets/merchbox-hero.jpg', fit: BoxFit.cover),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    Color.fromARGB(197, 0, 0, 0),
                    Color.fromARGB(93, 0, 0, 0),
                    Color.fromARGB(23, 0, 0, 0),
                  ],
                  stops: [0, 0.62, 1],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'MERCHANDISE PILIHAN',
                    style: TextStyle(
                      color: _lightOrange,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Temukan barang favoritmu.',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Produk pilihan yang siap menemani harimu.',
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _productCard(Map<String, dynamic> product) {
    final productId = _int(product['id']);
    final stock = _int(product['stock']);
    final quantity = _quantities[productId] ?? 1;
    final imageUrl = product['imageUrl'] as String?;
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 170,
            width: double.infinity,
            child: imageUrl == null || imageUrl.isEmpty
                ? _productPlaceholder(product['category'] as String?)
                : Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        _productPlaceholder(product['category'] as String?),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF3EF),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    product['category'] as String? ?? 'Merchandise',
                    style: const TextStyle(
                      color: _orange,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  product['name'] as String? ?? 'Produk MerchBox',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                if ((product['description'] as String? ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    product['description'] as String,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.black54, height: 1.35),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _money(_int(product['price'])),
                      style: const TextStyle(
                        color: _orange,
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                      ),
                    ),
                    Text(
                      'Stok $stock',
                      style: const TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _quantityButton(
                      icon: Icons.remove,
                      onPressed: quantity > 1
                          ? () => setState(
                              () => _quantities[productId] = quantity - 1,
                            )
                          : null,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text('$quantity'),
                    ),
                    _quantityButton(
                      icon: Icons.add,
                      onPressed: quantity < stock
                          ? () => setState(
                              () => _quantities[productId] = quantity + 1,
                            )
                          : null,
                    ),
                    const Spacer(),
                    Text(
                      'Stok $stock',
                      style: const TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_user == null)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _orange,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _openAuth,
                      icon: const Icon(Icons.login),
                      label: const Text('Login sekarang'),
                    ),
                  )
                else ...[
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: _orange,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _busy || stock < 1
                          ? null
                          : () => _addToCart(product),
                      child: const Text('Tambah ke keranjang'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _lightOrange,
                        foregroundColor: _ink,
                      ),
                      onPressed: _busy || stock < 1
                          ? null
                          : () => _buyNow(product),
                      icon: const Icon(Icons.flash_on_outlined),
                      label: const Text('Beli sekarang'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _cartItem(Map<String, dynamic> item) {
    final productId = _int(item['productId']);
    final quantity = _int(item['quantity']);
    final imageUrl = item['imageUrl'] as String?;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 72,
                height: 72,
                child: imageUrl == null || imageUrl.isEmpty
                    ? _productPlaceholder(null)
                    : Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _productPlaceholder(null),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['name'] as String? ?? 'Produk',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(_money(_int(item['price']))),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _quantityButton(
                        icon: Icons.remove,
                        onPressed: _busy
                            ? null
                            : () =>
                                  _changeCartQuantity(productId, quantity - 1),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text('$quantity'),
                      ),
                      _quantityButton(
                        icon: Icons.add,
                        onPressed: _busy || quantity >= 99
                            ? null
                            : () =>
                                  _changeCartQuantity(productId, quantity + 1),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Hapus',
              onPressed: _busy ? null : () => _changeCartQuantity(productId, 0),
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ),
    );
  }

  Widget _messageBanner() {
    if (_error.isEmpty && _notice.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _error.isNotEmpty ? _errorCard() : _noticeCard(),
    );
  }

  Widget _errorCard() => _banner(
    text: _error,
    color: const Color(0xFFFFECE8),
    icon: Icons.error_outline,
  );

  Widget _noticeCard() => _banner(
    text: _notice,
    color: const Color(0xFFE5F1EC),
    icon: Icons.check_circle_outline,
  );

  Widget _banner({
    required String text,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 19),
          const SizedBox(width: 9),
          Expanded(child: Text(text)),
          if (_error.isNotEmpty)
            IconButton(
              tooltip: 'Coba lagi',
              visualDensity: VisualDensity.compact,
              onPressed: () => _load(showLoading: true),
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
    );
  }

  Widget _emptyCard(String message, {Widget? action}) => Card(
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          const Icon(Icons.inventory_2_outlined, size: 34, color: _orange),
          const SizedBox(height: 10),
          Text(message, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 14), action],
        ],
      ),
    ),
  );

  Widget _productPlaceholder(String? category) => Container(
    color: const Color(0xFFEAF3EF),
    alignment: Alignment.center,
    child: Text(
      category == 'Pin'
          ? '📌'
          : category == 'Gantungan Kunci'
          ? '🔑'
          : '🎁',
      style: const TextStyle(fontSize: 52),
    ),
  );

  Widget _quantityButton({
    required IconData icon,
    required VoidCallback? onPressed,
  }) => SizedBox(
    width: 34,
    height: 34,
    child: IconButton(
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      onPressed: onPressed,
      iconSize: 17,
      style: IconButton.styleFrom(
        backgroundColor: const Color(0xFFF0F3F0),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      icon: Icon(icon),
    ),
  );
}

class AccountScreen extends StatefulWidget {
  const AccountScreen({
    super.key,
    required this.user,
    required this.onLogout,
    this.onOpenMaker,
    this.notifications,
    this.loadNotifications,
  });

  final Map<String, dynamic> user;
  final Future<String?> Function() onLogout;
  final VoidCallback? onOpenMaker;
  final List<Map<String, dynamic>>? notifications;
  final Future<List<Map<String, dynamic>>> Function()? loadNotifications;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _loggingOut = false;
  bool _loadingNotifications = false;
  String _error = '';
  String _notificationError = '';
  late List<Map<String, dynamic>> _notifications;

  @override
  void initState() {
    super.initState();
    _notifications = widget.notifications ?? [];
  }

  Future<void> _logout() async {
    setState(() {
      _loggingOut = true;
      _error = '';
    });
    final error = await widget.onLogout();
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _loggingOut = false;
      _error = error;
    });
  }

  Future<void> _refreshNotifications() async {
    final loadNotifications = widget.loadNotifications;
    if (loadNotifications == null) return;
    setState(() {
      _loadingNotifications = true;
      _notificationError = '';
    });
    try {
      final notifications = await loadNotifications();
      if (mounted) setState(() => _notifications = notifications);
    } catch (error) {
      if (mounted) {
        setState(
          () => _notificationError = error is ApiException
              ? error.message
              : 'Notifikasi tidak dapat dimuat. Coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => _loadingNotifications = false);
    }
  }

  Widget _accountDetail(String label, String? value, IconData icon) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: _orange),
      title: Text(label, style: const TextStyle(color: Colors.black54)),
      subtitle: Text(
        value == null || value.trim().isEmpty ? 'Belum diisi' : value,
        style: const TextStyle(
          color: _ink,
          fontWeight: FontWeight.w700,
          fontSize: 16,
        ),
      ),
    );
  }

  Widget _adminNotifications() {
    final unreadCount = _notifications.where((request) {
      return request['isRead'] != true && request['isRead'] != 1;
    }).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Text(
                'Notifikasi admin',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            if (unreadCount > 0) Badge(label: Text('$unreadCount')),
          ],
        ),
        const SizedBox(height: 8),
        if (_notificationError.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              _notificationError,
              style: const TextStyle(color: Colors.red),
            ),
          ),
        if (_loadingNotifications && _notifications.isEmpty)
          const Center(child: CircularProgressIndicator())
        else if (_notifications.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Belum ada notifikasi permintaan barang.'),
            ),
          )
        else
          ..._notifications.map((request) {
            final isRead = request['isRead'] == true || request['isRead'] == 1;
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              color: isRead ? Colors.white : const Color(0xFFFFF5E2),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request['productName'] as String? ?? 'Permintaan barang',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${request['name'] ?? 'Pengguna'} · ${request['email'] ?? ''}',
                      style: const TextStyle(color: Colors.black54),
                    ),
                    if ((request['message'] as String? ?? '').isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(request['message'] as String),
                    ],
                    if (!isRead) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Belum dibaca',
                        style: TextStyle(
                          color: _orange,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Informasi akun')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshNotifications,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    children: [
                      _accountDetail(
                        'Nama pengguna',
                        widget.user['name'] as String?,
                        Icons.person_outline,
                      ),
                      const Divider(height: 1),
                      _accountDetail(
                        'Email',
                        widget.user['email'] as String?,
                        Icons.email_outlined,
                      ),
                    ],
                  ),
                ),
              ),
              if (_error.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(_error, style: const TextStyle(color: Colors.red)),
              ],
              if (widget.notifications != null) _adminNotifications(),
              if (widget.onOpenMaker != null) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: widget.onOpenMaker,
                  icon: const Icon(Icons.dashboard_outlined),
                  label: const Text('Buka panel maker'),
                ),
              ],
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _loggingOut ? null : _logout,
                icon: const Icon(Icons.logout),
                label: Text(_loggingOut ? 'Memproses...' : 'Keluar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MakerScreen extends StatefulWidget {
  const MakerScreen({super.key, required this.api});
  final MerchApi api;

  @override
  State<MakerScreen> createState() => _MakerScreenState();
}

class _MakerScreenState extends State<MakerScreen> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController(text: '8000');
  final _stock = TextEditingController(text: '10');
  final _imageUrl = TextEditingController();

  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _requests = [];
  bool _loading = true;
  bool _busy = false;
  bool _showForm = false;
  bool _showRequests = false;
  bool _isPublished = false;
  int? _editId;
  String _category = 'Gantungan Kunci';
  String _error = '';
  String _notice = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    _stock.dispose();
    _imageUrl.dispose();
    super.dispose();
  }

  String _errorMessage(Object error) =>
      error is ApiException ? error.message : 'Terjadi kesalahan.';

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final results = await Future.wait([
        widget.api.adminProducts(),
        widget.api.requests(),
      ]);
      if (!mounted) return;
      setState(() {
        _products = results[0];
        _requests = results[1];
      });
    } catch (error) {
      if (mounted) setState(() => _error = _errorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openAccount() async {
    try {
      final user = await widget.api.currentUser();
      final notifications = await widget.api.requests();
      if (!mounted) return;
      if (user == null) {
        setState(
          () => _error = 'Sesi akun tidak ditemukan. Silakan login kembali.',
        );
        return;
      }
      setState(() => _requests = notifications);
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => AccountScreen(
            user: user,
            notifications: notifications,
            loadNotifications: widget.api.requests,
            onLogout: _logoutFromAccount,
          ),
        ),
      );
    } catch (error) {
      if (mounted) setState(() => _error = _errorMessage(error));
    }
  }

  Future<String?> _logoutFromAccount() async {
    try {
      await widget.api.logout();
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<void>(builder: (_) => const ShopScreen()),
          (route) => false,
        );
      }
      return null;
    } catch (error) {
      return _errorMessage(error);
    }
  }

  void _resetForm() {
    _editId = null;
    _name.clear();
    _description.clear();
    _price.text = '8000';
    _stock.text = '10';
    _imageUrl.clear();
    _category = 'Gantungan Kunci';
    _isPublished = false;
  }

  void _edit(Map<String, dynamic> product) {
    setState(() {
      _editId = _int(product['id']);
      _name.text = product['name'] as String? ?? '';
      _description.text = product['description'] as String? ?? '';
      _price.text = _int(product['price']).toString();
      _stock.text = _int(product['stock']).toString();
      _imageUrl.text = product['imageUrl'] as String? ?? '';
      _category = product['category'] as String? ?? 'Gantungan Kunci';
      _isPublished =
          product['isPublished'] == true || product['isPublished'] == 1;
      _showForm = true;
    });
  }

  Future<void> _save() async {
    final isEditing = _editId != null;
    final price = int.tryParse(_price.text.trim());
    final stock = int.tryParse(_stock.text.trim());
    if (_name.text.trim().isEmpty ||
        _description.text.trim().isEmpty ||
        price == null ||
        stock == null ||
        price < 0 ||
        stock < 0) {
      setState(() => _error = 'Nama, deskripsi, harga, dan stok wajib valid.');
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
      _notice = '';
    });
    final product = {
      'name': _name.text.trim(),
      'description': _description.text.trim(),
      'category': _category,
      'price': price,
      'stock': stock,
      'imageUrl': _imageUrl.text.trim(),
      'isPublished': _isPublished,
    };
    try {
      if (_editId == null) {
        await widget.api.createProduct(product);
      } else {
        await widget.api.updateProduct(_editId!, product);
      }
      _resetForm();
      setState(() {
        _showForm = false;
        _notice = isEditing
            ? 'Produk berhasil diperbarui.'
            : 'Produk berhasil ditambahkan.';
      });
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = _errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteProduct(Map<String, dynamic> product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus produk'),
        content: Text('Hapus ${product['name']}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.api.deleteProduct(_int(product['id']));
      setState(() => _notice = 'Produk berhasil dihapus.');
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = _errorMessage(error));
    }
  }

  Future<void> _markRead(int id) async {
    try {
      await widget.api.markRequestRead(id);
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = _errorMessage(error));
    }
  }

  Future<void> _deleteRequest(Map<String, dynamic> request) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus Permintaan'),
        content: const Text('Hapus Notifikasi permintaan ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.api.deleteRequest(_int(request['id']));
      setState(() => _notice = 'Notifikasi berhasil dihapus.');
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = _errorMessage(error));
    }
  }

  Widget _makerBanner(String text, Color color, IconData icon) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        Icon(icon, size: 19),
        const SizedBox(width: 9),
        Expanded(child: Text(text)),
      ],
    ),
  );

  Widget _productForm() => Card(
    margin: const EdgeInsets.only(bottom: 16),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _editId == null ? 'Tambah produk' : 'Edit produk',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Nama produk'),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _category,
            items: const [
              DropdownMenuItem(
                value: 'Gantungan Kunci',
                child: Text('Gantungan Kunci'),
              ),
              DropdownMenuItem(value: 'Pin', child: Text('Pin')),
            ],
            onChanged: (value) =>
                setState(() => _category = value ?? 'Gantungan Kunci'),
            decoration: const InputDecoration(labelText: 'Kategori'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _price,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Harga'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _stock,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Stok'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _imageUrl,
            decoration: const InputDecoration(
              labelText: 'URL gambar Cloudinary',
              hintText: 'https://res.cloudinary.com/...',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _description,
            minLines: 3,
            maxLines: 5,
            decoration: const InputDecoration(labelText: 'Deskripsi'),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _isPublished,
            onChanged: (value) => setState(() => _isPublished = value ?? false),
            title: const Text('Publikasikan agar tampil di toko'),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(_busy ? 'Memproses...' : 'Simpan produk'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy
                ? null
                : () => setState(() {
                    _resetForm();
                    _showForm = false;
                  }),
            child: const Text('Batal'),
          ),
        ],
      ),
    ),
  );

  Widget _makerProductCard(Map<String, dynamic> product) {
    final imageUrl = product['imageUrl'] as String?;
    final published =
        product['isPublished'] == true || product['isPublished'] == 1;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 170,
            width: double.infinity,
            child: imageUrl == null || imageUrl.trim().isEmpty
                ? _makerPlaceholder(product['category'] as String?)
                : Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        _makerPlaceholder(product['category'] as String?),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        product['name'] as String? ?? 'Produk',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    Text(
                      published ? 'Tayang' : 'Draft',
                      style: TextStyle(
                        color: published ? _orange : Colors.black54,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  product['description'] as String? ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Text(
                  '${_money(_int(product['price']))} · Stok ${_int(product['stock'])}',
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _edit(product),
                        child: const Text('Edit'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _deleteProduct(product),
                        child: const Text('Hapus'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _makerPlaceholder(String? category) => Container(
    color: const Color(0xFFEAF3EF),
    alignment: Alignment.center,
    child: Text(
      category == 'Pin'
          ? '📌'
          : category == 'Gantungan Kunci'
          ? '🔑'
          : '🎁',
      style: const TextStyle(fontSize: 52),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final unread = _requests
        .where((request) => request['isRead'] != true && request['isRead'] != 1)
        .length;
    return Scaffold(
      appBar: AppBar(
        title: const _Brand(),
        actions: [
          IconButton(
            tooltip: 'Permintaan masuk',
            onPressed: () => setState(() => _showRequests = !_showRequests),
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
          IconButton(
            tooltip: 'Informasi akun',
            onPressed: _openAccount,
            icon: const Icon(Icons.account_circle_outlined),
          ),
          IconButton(
            tooltip: 'Logout',
            onPressed: () async {
              await widget.api.logout();
              if (!context.mounted) return;
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute<void>(builder: (_) => const ShopScreen()),
                (route) => false,
              );
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  if (_error.isNotEmpty)
                    _makerBanner(
                      _error,
                      const Color(0xFFFFECE8),
                      Icons.error_outline,
                    )
                  else if (_notice.isNotEmpty)
                    _makerBanner(
                      _notice,
                      const Color(0xFFE5F1EC),
                      Icons.check_circle_outline,
                    ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: SizedBox(
                      height: 180,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            'assets/merchbox-hero.jpg',
                            fit: BoxFit.cover,
                          ),
                          const DecoratedBox(
                            decoration: BoxDecoration(color: Color(0x99000000)),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(22),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text(
                                  'HALAMAN MAKER · ADMIN MERCHBOX',
                                  style: TextStyle(
                                    color: _lightOrange,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1,
                                    fontSize: 10,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Kelola merchandise',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_showRequests)
                    Card(
                      margin: const EdgeInsets.only(bottom: 16),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Notifikasi permintaan barang',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 10),
                            if (_requests.isEmpty)
                              const Text('Belum ada permintaan barang.')
                            else
                              ..._requests.map(
                                (request) => Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color:
                                        request['isRead'] == true ||
                                            request['isRead'] == 1
                                        ? Colors.white
                                        : const Color(0xFFFFF5E2),
                                    border: Border.all(
                                      color: const Color(0xFFE7E1D8),
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        request['productName'] as String? ??
                                            'Permintaan barang',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        '${request['name']} · ${request['email']}',
                                      ),
                                      const SizedBox(height: 6),
                                      Text(request['message'] as String? ?? ''),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        children: [
                                          if (request['isRead'] != true &&
                                              request['isRead'] != 1)
                                            OutlinedButton(
                                              onPressed: () => _markRead(
                                                _int(request['id']),
                                              ),
                                              child: const Text(
                                                'Tandai dibaca',
                                              ),
                                            ),
                                          OutlinedButton(
                                            onPressed: () =>
                                                _deleteRequest(request),
                                            child: const Text('Hapus'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  if (_showForm) _productForm(),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Data Merchandise',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: _ink,
                              ),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () {
                          setState(() {
                            _resetForm();
                            _showForm = !_showForm;
                          });
                        },
                        icon: Icon(_showForm ? Icons.close : Icons.add),
                        label: Text(_showForm ? 'Tutup' : 'Tambah barang'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_products.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Text(
                          'Belum ada data merchandise.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    )
                  else
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final columns = _productColumnCount(
                          constraints.maxWidth,
                        );
                        const spacing = 14.0;
                        final cardWidth =
                            (constraints.maxWidth - spacing * (columns - 1)) /
                            columns;
                        return Wrap(
                          spacing: spacing,
                          children: _products
                              .map(
                                (product) => SizedBox(
                                  width: cardWidth,
                                  child: _makerProductCard(product),
                                ),
                              )
                              .toList(),
                        );
                      },
                    ),
                ],
              ),
            ),
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.api});

  final MerchApi api;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _register = false;
  bool _showPassword = false;
  bool _busy = false;
  String _error = '';

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      if (_register) {
        await widget.api.register(
          _nameController.text.trim(),
          _emailController.text.trim(),
          _passwordController.text,
        );
      } else {
        await widget.api.login(
          _emailController.text.trim(),
          _passwordController.text,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error is ApiException
              ? error.message
              : 'Tidak dapat terhubung ke server. Periksa URL API dan koneksi.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const _Brand()),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _register ? 'Buat akun baru.' : 'Selamat datang.',
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(
                                color: _ink,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _register
                              ? 'Daftar untuk mulai berbelanja di MerchBox.'
                              : 'Login untuk memesan merchandise favoritmu.',
                          style: const TextStyle(color: Colors.black54),
                        ),
                        const SizedBox(height: 20),
                        if (_error.isNotEmpty) ...[
                          Text(
                            _error,
                            style: const TextStyle(color: Colors.red),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (_register) ...[
                          TextFormField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Nama',
                            ),
                            validator: (value) =>
                                (value?.trim().length ?? 0) < 2
                                ? 'Nama minimal 2 karakter.'
                                : null,
                          ),
                          const SizedBox(height: 12),
                        ],
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(labelText: 'Email'),
                          validator: (value) =>
                              value == null || !value.contains('@')
                              ? 'Masukkan email yang valid.'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: !_showPassword,
                          decoration: InputDecoration(
                            labelText: 'Password',
                            suffixIcon: IconButton(
                              tooltip: _showPassword
                                  ? 'Sembunyikan password'
                                  : 'Lihat password',
                              onPressed: () => setState(
                                () => _showPassword = !_showPassword,
                              ),
                              icon: Icon(
                                _showPassword
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),
                            ),
                          ),
                          validator: (value) => (value?.length ?? 0) < 8
                              ? 'Password minimal 8 karakter.'
                              : null,
                        ),
                        const SizedBox(height: 18),
                        ElevatedButton(
                          onPressed: _busy ? null : _submit,
                          child: Text(
                            _busy
                                ? 'Memproses...'
                                : _register
                                ? 'Buat akun'
                                : 'Login',
                          ),
                        ),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() {
                                  _register = !_register;
                                  _error = '';
                                }),
                          child: Text(
                            _register
                                ? 'Sudah punya akun? Login'
                                : 'Belum punya akun? Daftar',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        RichText(
          text: const TextSpan(
            style: TextStyle(
              color: _ink,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
            ),
            children: [
              TextSpan(
                text: 'MERCH',
                style: TextStyle(
                  color: _ink,
                  fontStyle: FontStyle.italic,
                ),
              ),
              TextSpan(
                text: 'BOX',
                style: TextStyle(
                  color: _orange,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        const Icon(
          Icons.shopping_bag_outlined,
          size: 22,
          color: _orange,
        ),
      ],
    );
  }
}

int _int(Object? value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

int _productColumnCount(double width) {
  if (width >= 740) return 3;
  if (width >= 480) return 2;
  return 1;
}

String _money(int value) {
  final digits = value.toString();
  final grouped = digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  return 'Rp $grouped';
}
