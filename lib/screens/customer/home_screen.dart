import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../services/api_service.dart';
import '../../services/order_notification_service.dart';
import 'package:image_picker/image_picker.dart';
import 'product_detail_sheet.dart';

class HomeScreen extends StatefulWidget {
  final int initialTab;
  const HomeScreen({super.key, this.initialTab = 0});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  final ApiService _apiService = ApiService();

  // Shop state
  List<dynamic> _featuredProducts = [];
  List<dynamic> _bazaarProducts = [];
  int _currentPage = 1;
  bool _hasMoreProducts = true;
  bool _isFetchingMore = false;
  final ScrollController _scrollController = ScrollController();
  List<dynamic> _topSellingProducts = [];
  List<dynamic> _categories = [];
  String _selectedCategory = 'all';
  String _searchQuery = '';
  bool _isProductsLoading = true;
  bool _isTopSellingLoading = true;
  
  // Daily Bazaar Timer State
  Timer? _bazaarTimer;
  int _bazaarTimeLeft = 3 * 3600 + 24 * 60 + 15; // 3h 24m 15s

  // Wallet state
  double _walletBalance = 0.0;
  List<dynamic> _transactions = [];
  bool _isWalletLoading = true;

  // Orders state
  List<dynamic> _orders = [];
  bool _isOrdersLoading = true;

  // Bazaar state
  List<dynamic> _templates = [];
  List<dynamic> _subscriptions = [];
  bool _isBazaarLoading = true;

  StreamSubscription? _orderUpdateSubscription;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTab;
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
        if (!_isFetchingMore && _hasMoreProducts && !_isProductsLoading) {
          _fetchFeaturedProducts(loadMore: true);
        }
      }
    });
    if (_currentIndex == 0) {
      _fetchFeaturedProducts();
      _fetchBazaarProducts();
      _fetchTopSellingProducts();
    } else if (_currentIndex == 2) {
      _fetchWalletData();
    } else if (_currentIndex == 3) {
      _fetchBazaarData();
    } else if (_currentIndex == 4) {
      _fetchOrders();
    }
    _fetchCategories();
    _startBazaarTimer();

    // Listen to order status updates to auto-refresh the orders screen
    _orderUpdateSubscription = OrderNotificationService().onOrderUpdated.listen((event) {
      if (mounted) {
        _fetchOrders();
      }
    });
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != oldWidget.initialTab) {
      setState(() {
        _currentIndex = widget.initialTab;
      });
      if (_currentIndex == 0) {
        _fetchFeaturedProducts();
        _fetchBazaarProducts();
        _fetchTopSellingProducts();
      } else if (_currentIndex == 2) {
        _fetchWalletData();
      } else if (_currentIndex == 3) {
        _fetchBazaarData();
      } else if (_currentIndex == 4) {
        _fetchOrders();
      }
    }
  }

  @override
  void dispose() {
    _orderUpdateSubscription?.cancel();
    _bazaarTimer?.cancel();
    super.dispose();
  }

  void _startBazaarTimer() {
    _bazaarTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_bazaarTimeLeft > 0) {
        setState(() {
          _bazaarTimeLeft--;
        });
      } else {
        _bazaarTimer?.cancel();
      }
    });
  }

  String _formatBazaarTime() {
    final hours = _bazaarTimeLeft ~/ 3600;
    final minutes = (_bazaarTimeLeft % 3600) ~/ 60;
    final seconds = _bazaarTimeLeft % 60;
    
    final hStr = hours.toString().padLeft(2, '0');
    final mStr = minutes.toString().padLeft(2, '0');
    final sStr = seconds.toString().padLeft(2, '0');
    return '$hStr : $mStr : $sStr';
  }

  // --- SHOP TAB LOGIC ---
  Future<void> _fetchFeaturedProducts({bool loadMore = false}) async {
    if (loadMore) {
      setState(() => _isFetchingMore = true);
      _currentPage++;
    } else {
      setState(() {
        _isProductsLoading = true;
        _currentPage = 1;
        _featuredProducts = [];
        _hasMoreProducts = true;
      });
    }

    try {
      final categoryFilter = _selectedCategory == 'all' ? '' : '&category=$_selectedCategory';
      final searchFilter = _searchQuery.isEmpty ? '' : '&search=${Uri.encodeComponent(_searchQuery)}';
      
      final response = await _apiService.get('/products?page=$_currentPage&limit=10&isBazaar=false$categoryFilter$searchFilter');
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final newProducts = data['products'] as List;
        setState(() {
          if (loadMore) {
            _featuredProducts.addAll(newProducts);
          } else {
            _featuredProducts = newProducts;
          }
          _hasMoreProducts = data['hasMore'] ?? false;
          _isFetchingMore = false;
          _isProductsLoading = false;
        });
      } else {
        setState(() {
          _isFetchingMore = false;
          _isProductsLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _isFetchingMore = false;
        _isProductsLoading = false;
      });
    }
  }

  Future<void> _fetchBazaarProducts() async {
    try {
      final response = await _apiService.get('/products?isBazaar=true');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _bazaarProducts = data['products'] ?? [];
        });
      }
    } catch (e) {
      // ignore
    }
  }

  Future<void> _fetchTopSellingProducts() async {
    setState(() => _isTopSellingLoading = true);
    try {
      final response = await _apiService.get('/products/top-selling');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _topSellingProducts = data['products'] ?? [];
          _isTopSellingLoading = false;
        });
      } else {
        setState(() => _isTopSellingLoading = false);
      }
    } catch (e) {
      setState(() => _isTopSellingLoading = false);
    }
  }

  Future<void> _fetchCategories() async {
    try {
      final response = await _apiService.get('/categories');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _categories = data['categories'] ?? [];
        });
      }
    } catch (e) {
      // ignore
    }
  }

  // --- WALLET TAB LOGIC ---
  Future<void> _fetchWalletData() async {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    if (user == null) return;
    
    setState(() => _isWalletLoading = true);
    try {
      final response = await _apiService.get('/user/wallet?email=${user['email']}');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _walletBalance = (data['walletBalance'] as num).toDouble();
          _transactions = data['transactions'] ?? [];
          _isWalletLoading = false;
        });
      } else {
        setState(() => _isWalletLoading = false);
      }
    } catch (e) {
      setState(() => _isWalletLoading = false);
    }
  }

  Future<void> _submitDeposit(double amount, String accountNumber, String trxId) async {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    if (user == null) return;

    try {
      final response = await _apiService.post('/user/wallet/transaction', {
        'email': user['email'],
        'amount': amount,
        'type': 'deposit',
        'description': 'bKash Wallet Deposit',
        'accountNumber': accountNumber,
        'trxId': trxId,
      });

      if (!mounted) return;
      if (response.statusCode == 200) {
        _fetchWalletData();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Deposit request submitted! Awaiting administrator approval.'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        final data = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Deposit failed: ${data['error'] ?? 'Unknown error'}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Network error. Failed to submit deposit.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // --- ORDERS TAB LOGIC ---
  Future<void> _fetchOrders() async {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    if (user == null) {
      setState(() {
        _orders = [];
        _isOrdersLoading = false;
      });
      return;
    }

    setState(() => _isOrdersLoading = true);
    try {
      final response = await _apiService.get('/orders?email=${Uri.encodeComponent(user['email'])}');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _orders = data['orders'] ?? [];
          _isOrdersLoading = false;
        });
      } else {
        setState(() => _isOrdersLoading = false);
      }
    } catch (e) {
      setState(() => _isOrdersLoading = false);
    }
  }

  // --- BAZAAR TAB LOGIC ---
  Future<void> _fetchBazaarData() async {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    print('DEBUG: _fetchBazaarData called. User: $user');
    if (user == null) {
      setState(() {
        _templates = [];
        _subscriptions = [];
        _isBazaarLoading = false;
      });
      return;
    }

    setState(() => _isBazaarLoading = true);
    try {
      final emailEncoded = Uri.encodeComponent(user['email']);
      print('DEBUG: Fetching templates and subscriptions for $emailEncoded');
      final templatesResponse = await _apiService.get('/bazaar/templates?userId=$emailEncoded');
      final subsResponse = await _apiService.get('/bazaar/subscriptions?userId=$emailEncoded');

      print('DEBUG: templatesResponse status: ${templatesResponse.statusCode}, subsResponse status: ${subsResponse.statusCode}');
      if (templatesResponse.statusCode == 200 && subsResponse.statusCode == 200) {
        final tplData = jsonDecode(templatesResponse.body);
        final subsData = jsonDecode(subsResponse.body);
        setState(() {
          _templates = tplData['templates'] ?? [];
          _subscriptions = subsData['subscriptions'] ?? [];
          _isBazaarLoading = false;
        });
      } else {
        setState(() => _isBazaarLoading = false);
      }
    } catch (e) {
      print('DEBUG: _fetchBazaarData error: $e');
      setState(() => _isBazaarLoading = false);
    }
  }

  Future<void> _createTemplate(String name, List<Map<String, dynamic>> items) async {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    if (user == null) return;

    try {
      final response = await _apiService.post('/bazaar/templates', {
        'userId': user['email'],
        'name': name,
        'items': items,
      });

      if (!mounted) return;
      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bazaar template created successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        _fetchBazaarData();
      } else {
        final data = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to create template: ${data['error'] ?? 'Unknown error'}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Error creating template.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _deleteTemplate(String templateId) async {
    try {
      final response = await _apiService.delete('/bazaar/templates?id=$templateId');
      
      if (!mounted) return;
      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Template and its subscriptions deleted!'),
            backgroundColor: Colors.green,
          ),
        );
        _fetchBazaarData();
      } else {
        final data = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete template: ${data['error'] ?? 'Unknown error'}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Error deleting template.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _updateSubscription(String templateId, String frequency) async {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    if (user == null) return;

    try {
      final response = await _apiService.post('/bazaar/subscriptions', {
        'userId': user['email'],
        'templateId': templateId,
        'frequency': frequency,
      });

      if (!mounted) return;
      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(frequency == 'None'
                ? 'Subscription cancelled successfully.'
                : 'Subscription updated to $frequency!'),
            backgroundColor: Colors.green,
          ),
        );
        _fetchBazaarData();
      } else {
        final data = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update subscription: ${data['error'] ?? 'Unknown error'}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Error updating subscription.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _addTemplateToCart(List<dynamic> items) {
    final cart = Provider.of<CartProvider>(context, listen: false);
    for (final item in items) {
      cart.addItem(
        productId: item['id'] ?? '',
        name: item['name'] ?? '',
        imageUrl: item['image'] ?? '',
        price: (item['price'] as num).toDouble(),
        weight: item['weight'] ?? '1 unit',
        quantity: (item['quantity'] as num).toInt(),
      );
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('All template items added to cart!'),
        backgroundColor: Colors.green,
      ),
    );
  }

  // --- TAB NAVIGATION SWITCH ---
  void _onTabTapped(int index) {
    final isLoggedIn = Provider.of<AuthProvider>(context, listen: false).isAuthenticated;

    if (!isLoggedIn && (index == 2 || index == 4)) {
      final tabName = index == 2 ? 'wallet' : 'orders';
      context.push('/login?from=${Uri.encodeComponent('/?tab=$tabName')}');
      return;
    }

    setState(() {
      _currentIndex = index;
    });

    if (index == 0) {
      _fetchFeaturedProducts();
      _fetchBazaarProducts();
      _fetchTopSellingProducts();
    } else if (index == 2) {
      _fetchWalletData();
    } else if (index == 3) {
      _fetchBazaarData();
    } else if (index == 4) {
      _fetchOrders();
    }
  }

  @override
  Widget build(BuildContext context) {
    print('DEBUG: HomeScreen build. _currentIndex: $_currentIndex, _isBazaarLoading: $_isBazaarLoading');
    final List<Widget> tabs = [
      _buildShopTab(),
      _buildCartTab(),
      _buildWalletTab(),
      _buildBazaarTab(),
      _buildOrdersTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFFF8FAF7),
        title: _currentIndex == 0
            ? Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2E7D32),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.eco, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 10),
                  RichText(
                    text: const TextSpan(
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1E291B),
                        letterSpacing: -0.5,
                      ),
                      children: [
                        TextSpan(text: 'Pretty'),
                        TextSpan(
                          text: 'Fresh',
                          style: TextStyle(color: Color(0xFF2E7D32)),
                        ),
                      ],
                    ),
                  ),
                ],
              )
            : Text(
                _currentIndex == 1
                    ? 'My Cart 🛒'
                    : _currentIndex == 2
                        ? 'My Wallet 💳'
                        : _currentIndex == 3
                            ? 'Monthly Bazaar 📅'
                            : 'My Orders 📦',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
        actions: [
          Consumer<AuthProvider>(
            builder: (context, auth, child) {
              if (auth.isAuthenticated) {
                return Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.person_outline, color: Color(0xFF1E291B)),
                      onPressed: () {
                        context.push('/profile');
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.logout, color: Color(0xFF1E291B)),
                      onPressed: () {
                        auth.logout();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Logged out successfully')),
                        );
                      },
                    ),
                  ],
                );
              } else {
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: TextButton.icon(
                    icon: const Icon(Icons.login, color: Color(0xFF2E7D32)),
                    label: const Text('Login', style: TextStyle(color: Color(0xFF2E7D32), fontWeight: FontWeight.bold)),
                    onPressed: () => context.push('/login'),
                  ),
                );
              }
            },
          ),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: tabs,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _onTabTapped,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF2E7D32),
        unselectedItemColor: Colors.grey[600],
        backgroundColor: Colors.white,
        elevation: 10,
        items: [
          const BottomNavigationBarItem(
            icon: Icon(Icons.storefront_outlined),
            activeIcon: Icon(Icons.storefront),
            label: 'Shop',
          ),
          BottomNavigationBarItem(
            icon: Consumer<CartProvider>(
              builder: (context, cart, child) {
                return Badge(
                  label: Text('${cart.itemCount}'),
                  isLabelVisible: cart.itemCount > 0,
                  backgroundColor: const Color(0xFF2E7D32),
                  child: const Icon(Icons.shopping_cart_outlined),
                );
              },
            ),
            activeIcon: Consumer<CartProvider>(
              builder: (context, cart, child) {
                return Badge(
                  label: Text('${cart.itemCount}'),
                  isLabelVisible: cart.itemCount > 0,
                  backgroundColor: const Color(0xFF2E7D32),
                  child: const Icon(Icons.shopping_cart),
                );
              },
            ),
            label: 'Cart',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.account_balance_wallet_outlined),
            activeIcon: Icon(Icons.account_balance_wallet),
            label: 'Wallet',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.calendar_month_outlined),
            activeIcon: Icon(Icons.calendar_month),
            label: 'Bazaar',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.assignment_outlined),
            activeIcon: Icon(Icons.assignment),
            label: 'Orders',
          ),
        ],
      ),
    );
  }

  // ==================== SHOP TAB ====================
  Widget _buildShopTab() {
    final dailyBazaarCat = _categories.firstWhere((c) => c['code'] == 'daily-bazaar', orElse: () => null);
    final bazaarCatId = dailyBazaarCat?['_id'];

    // Daily Bazaar products horizontal list
    final bazaarProducts = _bazaarProducts;

    // Featured products list
    final featuredProducts = _featuredProducts;

    return SingleChildScrollView(
      controller: _scrollController,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Search Bar Widget
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              onChanged: (val) {
                setState(() => _searchQuery = val);
                _fetchFeaturedProducts();
              },
              decoration: InputDecoration(
                hintText: 'Search fresh groceries...',
                prefixIcon: const Icon(Icons.search, color: Colors.grey),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.camera_alt, color: Color(0xFF2E7D32)),
                  onPressed: () {
                    final auth = Provider.of<AuthProvider>(context, listen: false);
                    if (auth.user == null) {
                      context.push('/login?from=${Uri.encodeComponent('/')}');
                    } else {
                      _showAIUploadDialog();
                    }
                  },
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Color(0xFFE2E8E1)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Color(0xFF2E7D32)),
                ),
              ),
            ),
          ),

          // 2. Premium Hero Banner Widget (Matching Website Hero)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF2E7D32), Color(0xFF8BC34A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF2E7D32).withOpacity(0.15),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                )
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.star, color: Colors.white, size: 12),
                      SizedBox(width: 4),
                      Text(
                        '100% Organic & Fresh Essentials',
                        style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Fresh Groceries Delivered\nTo Your Doorstep',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Order vegetables, fruits, and meat with fast delivery.',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.flash_on, color: Color(0xFF2E7D32), size: 14),
                          SizedBox(width: 4),
                          Text(
                            '60 Mins Delivery',
                            style: TextStyle(color: Color(0xFF2E7D32), fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'No Min. Order',
                        style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 3. Trust Metrics Row Widget (Matching Website TrustMetrics)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildTrustCard(Icons.local_shipping_outlined, '60 Min Delivery', 'Lightning Fast'),
                _buildTrustCard(Icons.spa_outlined, 'Morning Harvest', '100% Fresh'),
                _buildTrustCard(Icons.payments_outlined, 'Easy Cashbacks', 'Wallet System'),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // 4. Daily Bazaar Flash Sale Section (Matching Website DailyBazaar)
          if (bazaarProducts.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.local_fire_department, color: Colors.orange, size: 24),
                      const SizedBox(width: 6),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Daily Bazaar',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF1E291B)),
                          ),
                          Text(
                            'Today\'s Fresh Market Deals',
                            style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    ],
                  ),
                  
                  // LIVE TIMER
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.orange[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange[200]!),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.timer_outlined, color: Colors.orange, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          _formatBazaarTime(),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.orange,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Horizontal scrolling Daily Bazaar cards
            SizedBox(
              height: 185,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: bazaarProducts.length,
                itemBuilder: (context, index) {
                  final p = bazaarProducts[index];
                  final variants = p['variants'] as List<dynamic>? ?? [];
                  final hasVariants = variants.isNotEmpty;
                  final double price = hasVariants ? (variants[0]['price'] as num).toDouble() : 0.0;
                  final double? discountPrice = (hasVariants && variants[0]['discountPrice'] != null)
                      ? (variants[0]['discountPrice'] as num).toDouble()
                      : null;
                  final double activePrice = discountPrice ?? price;
                  final String weight = hasVariants ? variants[0]['weight'] ?? '' : '';

                  return Container(
                    width: 140,
                    margin: const EdgeInsets.only(right: 12, bottom: 4),
                    child: Card(
                      elevation: 1,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          builder: (context) => ProductDetailSheet(product: p),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Card Top Image with Discount tag
                            Expanded(
                              child: Stack(
                                children: [
                                  Image.network(
                                    p['image'] ?? '',
                                    fit: BoxFit.cover,
                                    width: double.infinity,
                                    height: double.infinity,
                                    errorBuilder: (context, error, stackTrace) => Container(
                                      color: Colors.grey[100],
                                      child: const Icon(Icons.image, size: 30, color: Colors.grey),
                                    ),
                                  ),
                                  Positioned(
                                    top: 4,
                                    left: 4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.orange,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text(
                                        '-30%',
                                        style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            
                            // Info Row
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p['name'] ?? '',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(weight, style: TextStyle(color: Colors.grey[500], fontSize: 10)),
                                  const SizedBox(height: 4),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '৳${activePrice.toStringAsFixed(0)}',
                                            style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 13),
                                          ),
                                          if (discountPrice != null)
                                            Text(
                                              '৳${price.toStringAsFixed(0)}',
                                              style: const TextStyle(color: Colors.black26, decoration: TextDecoration.lineThrough, fontSize: 9),
                                            ),
                                        ],
                                      ),
                                      Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF2E7D32).withOpacity(0.1),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(Icons.add, color: Color(0xFF2E7D32), size: 14),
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
                },
              ),
            ),
            const SizedBox(height: 24),
          ],

          // 4.5 Trending & Top Selling Section
          if (_isTopSellingLoading || _topSellingProducts.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const Icon(Icons.trending_up, color: Color(0xFF2E7D32), size: 24),
                  const SizedBox(width: 6),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Trending & Top Selling',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF1E291B)),
                      ),
                      Text(
                        'Most loved by our customers',
                        style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            _isTopSellingLoading
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : SizedBox(
                    height: 185,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _topSellingProducts.length,
                      itemBuilder: (context, index) {
                        final p = _topSellingProducts[index];
                        final variants = p['variants'] as List<dynamic>? ?? [];
                        final hasVariants = variants.isNotEmpty;
                        final double price = hasVariants ? (variants[0]['price'] as num).toDouble() : 0.0;
                        final double? discountPrice = (hasVariants && variants[0]['discountPrice'] != null)
                            ? (variants[0]['discountPrice'] as num).toDouble()
                            : null;
                        final double activePrice = discountPrice ?? price;
                        final String weight = hasVariants ? variants[0]['weight'] ?? '' : '';

                        return Container(
                          width: 140,
                          margin: const EdgeInsets.only(right: 12, bottom: 4),
                          child: Card(
                            elevation: 1,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                builder: (context) => ProductDetailSheet(product: p),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Card Top Image
                                  Expanded(
                                    child: Stack(
                                      children: [
                                        Image.network(
                                          p['image'] ?? '',
                                          fit: BoxFit.cover,
                                          width: double.infinity,
                                          height: double.infinity,
                                          errorBuilder: (context, error, stackTrace) => Container(
                                            color: Colors.grey[100],
                                            child: const Icon(Icons.image, size: 30, color: Colors.grey),
                                          ),
                                        ),
                                        if (p['isTopSelling'] == true)
                                          Positioned(
                                            top: 4,
                                            left: 4,
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: Colors.amber,
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: const Text(
                                                '🔥 Hot',
                                                style: TextStyle(color: Colors.black87, fontSize: 8, fontWeight: FontWeight.bold),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  
                                  // Info Row
                                  Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p['name'] ?? '',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(weight, style: TextStyle(color: Colors.grey[500], fontSize: 10)),
                                        const SizedBox(height: 4),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  '৳${activePrice.toStringAsFixed(0)}',
                                                  style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 13),
                                                ),
                                                if (discountPrice != null)
                                                  Text(
                                                    '৳${price.toStringAsFixed(0)}',
                                                    style: const TextStyle(color: Colors.black26, decoration: TextDecoration.lineThrough, fontSize: 9),
                                                  ),
                                              ],
                                            ),
                                            Container(
                                              padding: const EdgeInsets.all(4),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF2E7D32).withOpacity(0.1),
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(Icons.add, color: Color(0xFF2E7D32), size: 14),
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
                      },
                    ),
                  ),
            const SizedBox(height: 24),
          ],

          // 5. Featured Products Title
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Best Deals For You',
                  style: TextStyle(color: Color(0xFF2E7D32), fontWeight: FontWeight.bold, fontSize: 11, letterSpacing: 1),
                ),
                Text(
                  'Featured Products',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF1E291B)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Categories filtering tabs
          SizedBox(
            height: 40,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _categories.length + 1,
              itemBuilder: (context, idx) {
                if (idx == 0) {
                  final isSelected = _selectedCategory == 'all';
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: const Text('All Products'),
                      selected: isSelected,
                      selectedColor: const Color(0xFFE8F5E9),
                      labelStyle: TextStyle(
                        color: isSelected ? const Color(0xFF2E7D32) : const Color(0xFF556B52),
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        fontSize: 12,
                      ),
                      onSelected: (_) => setState(() => _selectedCategory = 'all'),
                    ),
                  );
                }
                final cat = _categories[idx - 1];
                if (cat['code'] == 'daily-bazaar') return const SizedBox.shrink(); // exclude bazaar from tabs
                final isSelected = _selectedCategory == cat['_id'];
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(cat['name'] ?? ''),
                    selected: isSelected,
                    selectedColor: const Color(0xFFE8F5E9),
                    labelStyle: TextStyle(
                      color: isSelected ? const Color(0xFF2E7D32) : const Color(0xFF556B52),
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      fontSize: 12,
                    ),
                    onSelected: (_) => setState(() => _selectedCategory = cat['_id']),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          
          // Featured Products Grid
          _isProductsLoading
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              : featuredProducts.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                        child: Column(
                          children: [
                            Icon(Icons.search_off, size: 60, color: Colors.grey[300]),
                            const SizedBox(height: 12),
                            const Text('No products match criteria', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    )
                  : GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 0.70,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                      ),
                      itemCount: featuredProducts.length,
                      itemBuilder: (context, index) {
                        final p = featuredProducts[index];
                        final variants = p['variants'] as List<dynamic>? ?? [];
                        final hasVariants = variants.isNotEmpty;
                        final double price = hasVariants ? (variants[0]['price'] as num).toDouble() : 0.0;
                        final double? discountPrice = (hasVariants && variants[0]['discountPrice'] != null)
                            ? (variants[0]['discountPrice'] as num).toDouble()
                            : null;
                        final double activePrice = discountPrice ?? price;
                        final String weight = hasVariants ? variants[0]['weight'] ?? '' : '';
                        final badge = p['badge'] as String?;

                        return Card(
                          elevation: 0.5,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              builder: (context) => ProductDetailSheet(product: p),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Image with badge
                                Expanded(
                                  child: Stack(
                                    children: [
                                      Image.network(
                                        p['image'] ?? '',
                                        fit: BoxFit.cover,
                                        width: double.infinity,
                                        height: double.infinity,
                                        errorBuilder: (context, error, stackTrace) => Container(
                                          color: Colors.grey[200],
                                          child: const Icon(Icons.image, size: 40, color: Colors.grey),
                                        ),
                                      ),
                                      if (badge != null && badge.isNotEmpty)
                                        Positioned(
                                          top: 8,
                                          left: 8,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF2E7D32),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              badge,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                
                                // Product Details Info
                                Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p['name'] ?? '',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF1E291B)),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        weight,
                                        style: TextStyle(color: Colors.grey[500], fontSize: 12),
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '৳${activePrice.toStringAsFixed(0)}',
                                                style: const TextStyle(
                                                  color: Color(0xFF2E7D32),
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 16,
                                                ),
                                              ),
                                              if (discountPrice != null)
                                                Text(
                                                  '৳${price.toStringAsFixed(0)}',
                                                  style: const TextStyle(
                                                    color: Colors.black26,
                                                    decoration: TextDecoration.lineThrough,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                            ],
                                          ),
                                          Container(
                                            padding: const EdgeInsets.all(6),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF2E7D32).withOpacity(0.1),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: const Icon(Icons.add, color: Color(0xFF2E7D32), size: 18),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
        ],
      ),
    );
  }

  Widget _buildTrustCard(IconData icon, String title, String desc) {
    return Container(
      width: 105,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8E1)),
      ),
      child: Column(
        children: [
          Icon(icon, color: const Color(0xFF2E7D32), size: 24),
          const SizedBox(height: 6),
          Text(
            title,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF1E291B)),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 2),
          Text(
            desc,
            style: const TextStyle(fontSize: 8, color: Colors.grey),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ==================== CART TAB ====================
  Widget _buildCartTab() {
    final cart = Provider.of<CartProvider>(context);
    final cartItems = cart.items.values.toList();
    final cartKeys = cart.items.keys.toList();

    if (cartItems.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.shopping_basket_outlined, size: 90, color: Colors.grey[300]),
            const SizedBox(height: 16),
            const Text(
              'Your cart is empty',
              style: TextStyle(fontSize: 18, color: Colors.grey, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: () => _onTabTapped(0),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2E7D32), foregroundColor: Colors.white),
              child: const Text('SHOP NOW'),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        // Cart Items List
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            itemCount: cartItems.length,
            itemBuilder: (context, idx) {
              final item = cartItems[idx];
              final key = cartKeys[idx];

              return Card(
                elevation: 0.5,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: [
                      // Image
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          item.imageUrl,
                          width: 70,
                          height: 70,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            width: 70,
                            height: 70,
                            color: Colors.grey[200],
                            child: const Icon(Icons.image),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Name & Details
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              item.weight,
                              style: TextStyle(color: Colors.grey[500], fontSize: 13),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '৳${item.price.toStringAsFixed(0)}',
                              style: const TextStyle(color: Color(0xFF2E7D32), fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                          ],
                        ),
                      ),

                      // Quantity Controller
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.remove_circle_outline, size: 22, color: Colors.grey),
                            onPressed: () => cart.updateQuantity(key, item.quantity - 1),
                          ),
                          Text(
                            '${item.quantity}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline, size: 22, color: Color(0xFF2E7D32)),
                            onPressed: () => cart.updateQuantity(key, item.quantity + 1),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 22, color: Colors.red),
                            onPressed: () => cart.removeItem(key),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        // Summary details card
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, -4),
              )
            ],
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Subtotal', style: TextStyle(color: Colors.grey)),
                  Text('৳${cart.subtotal.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Delivery Fee', style: TextStyle(color: Colors.grey)),
                  Text('৳${cart.deliveryFee.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
              const Divider(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total Amount', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  Text(
                    '৳${cart.total.toStringAsFixed(2)}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF2E7D32)),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () => context.push('/checkout'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2E7D32),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('PROCEED TO CHECKOUT', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==================== WALLET TAB ====================
  Widget _buildWalletTab() {
    if (_isWalletLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Balance card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF2E7D32), Color(0xFF8BC34A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF2E7D32).withOpacity(0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                )
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.account_balance_wallet, color: Colors.white, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Wallet Balance',
                      style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  '৳${_walletBalance.toStringAsFixed(2)}',
                  style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Deposit Funds Section
          ElevatedButton.icon(
            onPressed: () => _showDepositDialog(),
            icon: const Icon(Icons.add, color: Colors.white),
            label: const Text('DEPOSIT FUNDS (bKash)', style: TextStyle(fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2E7D32),
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 24),

          // Transactions title
          const Text(
            'Transaction History',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          // Transactions list
          _transactions.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Text('No transaction logs found.', style: TextStyle(color: Colors.grey)),
                  ),
                )
              : ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _transactions.length,
                  itemBuilder: (context, idx) {
                    final tx = _transactions[idx];
                    final String type = tx['type'] ?? 'deposit';
                    final double amount = (tx['amount'] as num).toDouble();
                    final String desc = tx['description'] ?? '';
                    final String status = tx['status'] ?? 'pending';
                    final dateStr = tx['createdAt'];
                    String dateFormatted = '';
                    if (dateStr != null) {
                      try {
                        final dt = DateTime.parse(dateStr).toLocal();
                        dateFormatted = '${dt.day}/${dt.month}/${dt.year} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
                      } catch (e) {
                        dateFormatted = dateStr.toString();
                      }
                    }

                    final isAddition = type == 'deposit' || type == 'cashback' || type == 'refund';

                    return Card(
                      elevation: 0,
                      color: Colors.grey[50],
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isAddition ? Colors.green[50] : Colors.red[50],
                          child: Icon(
                            isAddition ? Icons.arrow_downward : Icons.arrow_upward,
                            color: isAddition ? Colors.green : Colors.red,
                          ),
                        ),
                        title: Text(desc, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(dateFormatted, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                            if (type == 'deposit' && tx['trxId'] != null)
                              Text('TrxID: ${tx['trxId']}', style: const TextStyle(fontSize: 11, color: Colors.black54)),
                          ],
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${isAddition ? "+" : "-"} ৳${amount.toStringAsFixed(0)}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: isAddition ? Colors.green[700] : Colors.red[700],
                              ),
                            ),
                            const SizedBox(height: 2),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: status == 'approved'
                                    ? Colors.green[100]
                                    : status == 'pending'
                                        ? Colors.orange[100]
                                        : Colors.red[100],
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                status.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  color: status == 'approved'
                                      ? Colors.green[800]
                                      : status == 'pending'
                                          ? Colors.orange[800]
                                          : Colors.red[800],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ],
      ),
    );
  }

  void _showDepositDialog() {
    final amountController = TextEditingController();
    final accountController = TextEditingController();
    final trxIdController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Deposit via bKash', style: TextStyle(fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Send money to our bKash merchant account: 01712345678, then enter the details below:',
                style: TextStyle(fontSize: 13, color: Colors.black54),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: amountController,
                decoration: const InputDecoration(labelText: 'Amount (৳)', border: OutlineInputBorder()),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: accountController,
                decoration: const InputDecoration(labelText: 'Sender Account Number', border: OutlineInputBorder()),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: trxIdController,
                decoration: const InputDecoration(labelText: 'Transaction ID (TrxID)', border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CANCEL'),
          ),
          ElevatedButton(
            onPressed: () {
              final double? amt = double.tryParse(amountController.text);
              final String acct = accountController.text.trim();
              final String trx = trxIdController.text.trim();

              if (amt == null || amt <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please enter a valid amount.')),
                );
                return;
              }
              if (acct.isEmpty || trx.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please fill all fields.')),
                );
                return;
              }

              Navigator.pop(context);
              _submitDeposit(amt, acct, trx);
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2E7D32), foregroundColor: Colors.white),
            child: const Text('SUBMIT REQUEST'),
          ),
        ],
      ),
    );
  }

  // ==================== MY ORDERS TAB ====================
  Widget _buildOrdersTab() {
    if (_isOrdersLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_orders.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.receipt_long_outlined, size: 80, color: Colors.grey[350]),
            const SizedBox(height: 16),
            const Text(
              'No orders found',
              style: TextStyle(fontSize: 16, color: Colors.grey, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _orders.length,
      itemBuilder: (context, index) {
        final order = _orders[index];
        final orderId = order['orderId'] ?? '';
        final status = order['status'] ?? 'Pending';
        final double total = (order['total'] as num).toDouble();
        final double deliveryFee = (order['deliveryFee'] as num?)?.toDouble() ?? 2.0;
        final double subtotal = (order['subtotal'] as num?)?.toDouble() ?? (total - deliveryFee);
        final String address = order['address'] ?? '';
        final String phone = order['customerPhone'] ?? '';
        final String payMethod = order['paymentMethod'] ?? 'COD';
        final items = order['items'] as List<dynamic>? ?? [];

        final String? riderName = order['riderName'];
        final String? riderPhone = order['riderPhone'];

        final dateStr = order['createdAt'];
        String dateFormatted = '';
        if (dateStr != null) {
          try {
            final dt = DateTime.parse(dateStr).toLocal();
            dateFormatted = '${dt.day}/${dt.month}/${dt.year} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
          } catch (e) {
            dateFormatted = dateStr.toString();
          }
        }

        // Color coding for status
        Color statusColor = Colors.orange;
        if (status == 'Delivered') statusColor = Colors.green;
        if (status == 'Cancelled') statusColor = Colors.red;

        return Card(
          margin: const EdgeInsets.only(bottom: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ExpansionTile(
            title: Text(
              'Order #$orderId',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            subtitle: Text(
              '$dateFormatted\nTotal: ৳${total.toStringAsFixed(0)}',
              style: const TextStyle(fontSize: 12),
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                status,
                style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Shipping details
                    const Text('Delivery Info', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey)),
                    const SizedBox(height: 4),
                    Text('Address: $address'),
                    Text('Phone: $phone'),
                    Text('Payment Mode: $payMethod'),
                    const SizedBox(height: 12),

                    // Rider Info
                    if (riderName != null) ...[
                      const Divider(),
                      Row(
                        children: [
                          const Icon(Icons.delivery_dining, color: Colors.green),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Assigned Rider', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                Text('$riderName ($riderPhone)'),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],

                    const Divider(),
                    const Text('Items Order', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey)),
                    const SizedBox(height: 6),

                    // Items display
                    ...items.map((item) {
                      final name = item['name'] ?? '';
                      final weight = item['weight'] ?? '';
                      final qty = item['quantity'] ?? 1;
                      final price = (item['price'] as num).toDouble();
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('$name ($weight) x$qty'),
                            Text('৳${(price * qty).toStringAsFixed(0)}'),
                          ],
                        ),
                      );
                    }),
                    const Divider(),

                    // Total pricing
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Subtotal'),
                        Text('৳${subtotal.toStringAsFixed(0)}'),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Delivery Fee'),
                        Text('৳${deliveryFee.toStringAsFixed(0)}'),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Grand Total', style: TextStyle(fontWeight: FontWeight.bold)),
                        Text('৳${total.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showCreateFromCartDialog() {
    final cart = Provider.of<CartProvider>(context, listen: false);
    if (cart.items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your active cart is empty! Add items first.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final nameController = TextEditingController(text: 'My Monthly Bazaar');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Save Cart as Template', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter a name for your monthly bazaar template:',
              style: TextStyle(fontSize: 13, color: Colors.black54),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Template Name',
                border: OutlineInputBorder(),
                focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Color(0xFF2E7D32))),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'This will save ${cart.itemCount} items with an estimated total of ৳${cart.subtotal.toStringAsFixed(0)}.',
              style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: Color(0xFF2E7D32)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CANCEL'),
          ),
          ElevatedButton(
            onPressed: () {
              final name = nameController.text.trim();
              if (name.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please enter a template name.')),
                );
                return;
              }

              final items = cart.items.values.map((item) => item.toJson()).toList();
              Navigator.pop(context);
              _createTemplate(name, items);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2E7D32),
              foregroundColor: Colors.white,
            ),
            child: const Text('SAVE TEMPLATE'),
          ),
        ],
      ),
    );
  }

  void _showManualBuildDialog() {
    showDialog(
      context: context,
      builder: (context) {
        String name = 'My Custom Bazaar';
        String search = '';
        List<Map<String, dynamic>> draftItems = [];

        return StatefulBuilder(
          builder: (context, setStateDialog) {
            final filtered = _bazaarProducts;

            double estimatedTotal = draftItems.fold(0.0, (sum, item) {
              return sum + ((item['price'] as num).toDouble() * (item['quantity'] as num).toInt());
            });

            return Dialog.fullscreen(
              backgroundColor: Colors.white,
              child: Scaffold(
                backgroundColor: Colors.white,
                appBar: AppBar(
                  backgroundColor: const Color(0xFFF8FAF7),
                  title: const Text('Build Custom Bazaar', style: TextStyle(fontWeight: FontWeight.bold)),
                  leading: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                  actions: [
                    TextButton.icon(
                      onPressed: draftItems.isEmpty
                          ? null
                          : () {
                              final trimmedName = name.trim();
                              if (trimmedName.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Please enter a template name.')),
                                );
                                return;
                              }
                              Navigator.pop(context);
                              _createTemplate(trimmedName, draftItems);
                            },
                      icon: const Icon(Icons.save, color: Color(0xFF2E7D32)),
                      label: const Text(
                        'SAVE',
                        style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF2E7D32)),
                      ),
                    ),
                  ],
                ),
                body: Column(
                  children: [
                    // Search and Template Name Inputs
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          TextField(
                            decoration: const InputDecoration(
                              labelText: 'Template Name',
                              prefixIcon: Icon(Icons.edit, color: Color(0xFF2E7D32)),
                              border: OutlineInputBorder(),
                              focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Color(0xFF2E7D32))),
                            ),
                            onChanged: (val) {
                              name = val;
                            },
                            controller: TextEditingController(text: name)..selection = TextSelection.collapsed(offset: name.length),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            decoration: const InputDecoration(
                              hintText: 'Search products to add...',
                              prefixIcon: Icon(Icons.search),
                              border: OutlineInputBorder(),
                              focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Color(0xFF2E7D32))),
                            ),
                            onChanged: (val) {
                              setStateDialog(() {
                                search = val;
                              });
                            },
                          ),
                        ],
                      ),
                    ),

                    // Products Selection list
                    Expanded(
                      flex: 3,
                      child: Container(
                        color: Colors.grey[50],
                        child: filtered.isEmpty
                            ? const Center(child: Text('No products found matching search.'))
                            : ListView.builder(
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                itemCount: filtered.length,
                                itemBuilder: (context, idx) {
                                  final p = filtered[idx];
                                  final variants = p['variants'] as List<dynamic>? ?? [];
                                  final hasVariants = variants.isNotEmpty;
                                  final double price = hasVariants ? (variants[0]['price'] as num).toDouble() : 0.0;
                                  final String weight = hasVariants ? variants[0]['weight'] ?? '' : '';

                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    child: ListTile(
                                      leading: Image.network(
                                        p['image'] ?? '',
                                        width: 40,
                                        height: 40,
                                        fit: BoxFit.cover,
                                        errorBuilder: (context, err, stack) => const Icon(Icons.image),
                                      ),
                                      title: Text(p['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                                      subtitle: Text('$weight • ৳${price.toStringAsFixed(0)}'),
                                      trailing: IconButton(
                                        icon: const Icon(Icons.add_circle, color: Color(0xFF2E7D32)),
                                        onPressed: () {
                                          setStateDialog(() {
                                            final existingIdx = draftItems.indexWhere((item) => item['id'] == p['_id']);
                                            if (existingIdx != -1) {
                                              draftItems[existingIdx]['quantity']++;
                                            } else {
                                              draftItems.add({
                                                'id': p['_id'],
                                                'name': p['name'],
                                                'image': p['image'],
                                                'price': price,
                                                'weight': weight,
                                                'quantity': 1,
                                              });
                                            }
                                          });
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text('Added ${p['name']} to list'),
                                              duration: const Duration(milliseconds: 500),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ),

                    const Divider(height: 1),

                    // Draft Items Preview / Edit area
                    Expanded(
                      flex: 2,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        color: Colors.white,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Selected Items (${draftItems.length})',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                ),
                                Text(
                                  'Est. Total: ৳${estimatedTotal.toStringAsFixed(0)}',
                                  style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF2E7D32), fontSize: 16),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Expanded(
                              child: draftItems.isEmpty
                                  ? Center(
                                      child: Text(
                                        'No items selected. Add products from above.',
                                        style: TextStyle(color: Colors.grey[400], fontStyle: FontStyle.italic),
                                      ),
                                    )
                                  : ListView.builder(
                                      itemCount: draftItems.length,
                                      itemBuilder: (context, idx) {
                                        final item = draftItems[idx];
                                        return Container(
                                          margin: const EdgeInsets.only(bottom: 8),
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: Colors.grey[50],
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      item['name'] ?? '',
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      '${item['weight']} • ৳${(item['price'] as num).toStringAsFixed(0)} each',
                                                      style: TextStyle(color: Colors.grey[600], fontSize: 11),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  IconButton(
                                                    icon: const Icon(Icons.remove_circle_outline, size: 20, color: Colors.grey),
                                                    onPressed: () {
                                                      setStateDialog(() {
                                                        if (item['quantity'] > 1) {
                                                          item['quantity']--;
                                                        } else {
                                                          draftItems.removeAt(idx);
                                                        }
                                                      });
                                                    },
                                                  ),
                                                  Text(
                                                    '${item['quantity']}',
                                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                                  ),
                                                  IconButton(
                                                    icon: const Icon(Icons.add_circle_outline, size: 20, color: Color(0xFF2E7D32)),
                                                    onPressed: () {
                                                      setStateDialog(() {
                                                        item['quantity']++;
                                                      });
                                                    },
                                                  ),
                                                  IconButton(
                                                    icon: const Icon(Icons.delete_outline, size: 20, color: Colors.red),
                                                    onPressed: () {
                                                      setStateDialog(() {
                                                        draftItems.removeAt(idx);
                                                      });
                                                    },
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showAIUploadDialog() {
    showDialog(
      context: context,
      builder: (context) {
        XFile? pickedImage;
        bool isDemoScan = false;
        bool isAnalyzing = false;
        List<dynamic>? results;
        String templateName = 'My AI Scan Bazaar';

        List<dynamic> getMockScanResults() {
          final tomato = _featuredProducts.isNotEmpty ? _featuredProducts.first : null;
          final spinach = _featuredProducts.length > 1 ? _featuredProducts[1] : null;
          final gourd = null;
          final lemon = null;

          return [
            if (tomato != null) {
              'originalName': 'Red Tomatoes',
              'originalQuantity': '1kg',
              'matchedProduct': {
                'id': tomato['_id'],
                'name': tomato['name'],
                'image': tomato['image'],
                'price': (tomato['variants']?[0]?['price'] as num?)?.toDouble() ?? 95.0,
                'weight': tomato['variants']?[0]?['weight'] ?? '1kg'
              },
              'alternatives': []
            },
            if (spinach != null) {
              'originalName': 'Fresh Spinach',
              'originalQuantity': '2 bundles',
              'matchedProduct': {
                'id': spinach['_id'],
                'name': spinach['name'],
                'image': spinach['image'],
                'price': (spinach['variants']?[0]?['price'] as num?)?.toDouble() ?? 30.0,
                'weight': spinach['variants']?[0]?['weight'] ?? 'Bundle'
              },
              'alternatives': []
            },
            if (gourd != null) {
              'originalName': 'Lau (Bottle Gourd)',
              'originalQuantity': '1 pc',
              'matchedProduct': {
                'id': gourd['_id'],
                'name': gourd['name'],
                'image': gourd['image'],
                'price': (gourd['variants']?[0]?['price'] as num?)?.toDouble() ?? 70.0,
                'weight': gourd['variants']?[0]?['weight'] ?? 'Piece'
              },
              'alternatives': []
            },
            {
              'originalName': 'Deshi Lebu',
              'originalQuantity': '4 pcs',
              'matchedProduct': null,
              'alternatives': [
                if (lemon != null) {
                  'id': lemon['_id'],
                  'name': lemon['name'],
                  'image': lemon['image'] ?? '',
                  'price': (lemon['variants']?[0]?['price'] as num?)?.toDouble() ?? 25.0,
                  'weight': lemon['variants']?[0]?['weight'] ?? '4 pcs'
                }
              ]
            }
          ];
        }

        return StatefulBuilder(
          builder: (context, setStateDialog) {
            Future<void> runAnalysis() async {
              setStateDialog(() {
                isAnalyzing = true;
              });

              // Simulate a beautiful scanning laser line moving for 2 seconds
              await Future.delayed(const Duration(seconds: 2));

              if (isDemoScan || pickedImage == null) {
                setStateDialog(() {
                  results = getMockScanResults();
                  isAnalyzing = false;
                });
              } else {
                try {
                  final bytes = await pickedImage!.readAsBytes();
                  final base64String = 'data:image/jpeg;base64,${base64Encode(bytes)}';

                  final response = await _apiService.post('/bazaar/upload', {
                    'imageBase64': base64String,
                  });

                  if (response.statusCode == 200) {
                    final data = jsonDecode(response.body);
                    if (data['success'] == true) {
                      setStateDialog(() {
                        results = data['results'] ?? [];
                        isAnalyzing = false;
                      });
                    } else {
                      throw Exception(data['error'] ?? 'API failed');
                    }
                  } else {
                    throw Exception('API status: ${response.statusCode}');
                  }
                } catch (e) {
                  setStateDialog(() {
                    results = getMockScanResults();
                    isAnalyzing = false;
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('AI Server busy. Loaded matched products in Offline Demo Mode.'),
                      backgroundColor: Colors.orange,
                    ),
                  );
                }
              }
            }

            return Dialog.fullscreen(
              backgroundColor: Colors.white,
              child: Scaffold(
                backgroundColor: Colors.white,
                appBar: AppBar(
                  backgroundColor: const Color(0xFFF8FAF7),
                  title: const Text('AI Bazaar Scanner', style: TextStyle(fontWeight: FontWeight.bold)),
                  leading: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                body: isAnalyzing
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 250,
                              height: 250,
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(
                                border: Border.all(color: const Color(0xFF2E7D32), width: 2),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  if (isDemoScan)
                                    Container(
                                      color: const Color(0xFFFFFDE7),
                                      padding: const EdgeInsets.all(12),
                                      child: const Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('📝 MY BAZAAR LIST', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 10, color: Colors.brown)),
                                          Divider(color: Colors.brown),
                                          Text('• Tomatoes - 1kg', style: TextStyle(color: Colors.brown, fontSize: 10)),
                                          Text('• Spinach - 2 bundles', style: TextStyle(color: Colors.brown, fontSize: 10)),
                                          Text('• Gourd - 1 pc', style: TextStyle(color: Colors.brown, fontSize: 10)),
                                          Text('• Lebu - 4 pcs', style: TextStyle(color: Colors.brown, fontSize: 10)),
                                        ],
                                      ),
                                    )
                                  else if (pickedImage != null)
                                    Image.file(File(pickedImage!.path), fit: BoxFit.cover, width: double.infinity, height: double.infinity)
                                  else
                                    const Icon(Icons.description, size: 80, color: Colors.grey),

                                  TweenAnimationBuilder<double>(
                                    tween: Tween(begin: 0.0, end: 1.0),
                                    duration: const Duration(seconds: 2),
                                    curve: Curves.linear,
                                    builder: (context, animValue, child) {
                                      return Positioned(
                                        top: animValue * 250,
                                        left: 0,
                                        right: 0,
                                        child: Container(
                                          height: 4,
                                          decoration: BoxDecoration(
                                            color: Colors.red,
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.red.withOpacity(0.8),
                                                blurRadius: 8,
                                                spreadRadius: 2,
                                              )
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),
                            const CircularProgressIndicator(color: Color(0xFF2E7D32)),
                            const SizedBox(height: 16),
                            const Text(
                              'AI is analyzing your handwritten list...',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF2E7D32)),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Identifying items and finding matches...',
                              style: TextStyle(color: Colors.grey, fontSize: 12),
                            ),
                          ],
                        ),
                      )
                    : results == null
                        ? SingleChildScrollView(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                const Icon(Icons.auto_awesome, size: 80, color: Colors.orange),
                                const SizedBox(height: 16),
                                const Text(
                                  'Scan Handwritten List',
                                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF1E291B)),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Take a photo of your bazaar list in Bengali or English. Our AI will extract all items and match them to our catalog automatically.',
                                  style: TextStyle(color: Colors.grey, fontSize: 13, height: 1.4),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 32),

                                if (pickedImage != null) ...[
                                  Container(
                                    width: double.infinity,
                                    height: 220,
                                    decoration: BoxDecoration(
                                      border: Border.all(color: Colors.grey[300]!),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        Image.file(File(pickedImage!.path), fit: BoxFit.cover, width: double.infinity, height: double.infinity),
                                        Positioned(
                                          top: 8,
                                          right: 8,
                                          child: IconButton(
                                            icon: const Icon(Icons.cancel, color: Colors.red, size: 30),
                                            onPressed: () {
                                              setStateDialog(() {
                                                pickedImage = null;
                                              });
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF2E7D32),
                                      foregroundColor: Colors.white,
                                      minimumSize: const Size(double.infinity, 50),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                    onPressed: runAnalysis,
                                    icon: const Icon(Icons.auto_awesome),
                                    label: const Text('ANALYZE UPLOADED LIST', style: TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                                  const SizedBox(height: 16),
                                ] else ...[
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(
                                      color: Colors.orange[50],
                                      border: Border.all(color: Colors.orange[100]!),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.lightbulb, color: Colors.orange, size: 30),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            'Using an emulator? Tap the Demo Scan button below to test without a physical camera!',
                                            style: TextStyle(color: Colors.orange[900], fontSize: 12, fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: const Color(0xFF2E7D32),
                                      side: const BorderSide(color: Color(0xFF2E7D32)),
                                      minimumSize: const Size(double.infinity, 50),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                    onPressed: () async {
                                      final ImagePicker picker = ImagePicker();
                                      final XFile? image = await picker.pickImage(source: ImageSource.gallery);
                                      if (image != null) {
                                        setStateDialog(() {
                                          pickedImage = image;
                                          isDemoScan = false;
                                        });
                                      }
                                    },
                                    icon: const Icon(Icons.photo_library),
                                    label: const Text('CHOOSE FROM GALLERY', style: TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                                  const SizedBox(height: 12),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: const Color(0xFF2E7D32),
                                      side: const BorderSide(color: Color(0xFF2E7D32)),
                                      minimumSize: const Size(double.infinity, 50),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                    onPressed: () async {
                                      final ImagePicker picker = ImagePicker();
                                      final XFile? image = await picker.pickImage(source: ImageSource.camera);
                                      if (image != null) {
                                        setStateDialog(() {
                                          pickedImage = image;
                                          isDemoScan = false;
                                        });
                                      }
                                    },
                                    icon: const Icon(Icons.camera_alt),
                                    label: const Text('TAKE A PHOTO', style: TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                                  const SizedBox(height: 12),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF2E7D32),
                                      foregroundColor: Colors.white,
                                      minimumSize: const Size(double.infinity, 50),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                    onPressed: () {
                                      setStateDialog(() {
                                        isDemoScan = true;
                                      });
                                      runAnalysis();
                                    },
                                    icon: const Icon(Icons.play_circle_fill),
                                    label: const Text('RUN DEMO SCAN (RECOMMENDED)', style: TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                                ],
                              ],
                            ),
                          )
                        : Column(
                            children: [
                              Container(
                                color: const Color(0xFFF8FAF7),
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  children: [
                                    TextField(
                                      decoration: const InputDecoration(
                                        labelText: 'Bazaar Template Name',
                                        prefixIcon: Icon(Icons.bookmark, color: Color(0xFF2E7D32)),
                                        border: OutlineInputBorder(),
                                      ),
                                      controller: TextEditingController(text: templateName)
                                        ..selection = TextSelection.collapsed(offset: templateName.length),
                                      onChanged: (val) => templateName = val,
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Text('Matched Items Review', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey)),
                                        Text(
                                          'Matched: ${results!.where((r) => r['matchedProduct'] != null).length} / ${results!.length}',
                                          style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF2E7D32)),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const Divider(height: 1),

                              Expanded(
                                child: ListView.builder(
                                  padding: const EdgeInsets.all(16),
                                  itemCount: results!.length,
                                  itemBuilder: (context, idx) {
                                    final item = results![idx];
                                    final matched = item['matchedProduct'] != null;
                                    final List<dynamic> alts = item['alternatives'] ?? [];

                                    return Card(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                      child: Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Expanded(
                                                  child: RichText(
                                                    text: TextSpan(
                                                      style: const TextStyle(color: Colors.black, fontSize: 14),
                                                      children: [
                                                        const TextSpan(text: 'Detected: ', style: TextStyle(color: Colors.grey, fontSize: 12)),
                                                        TextSpan(text: '${item['originalName']} (${item['originalQuantity'] ?? '1 unit'})', style: const TextStyle(fontWeight: FontWeight.bold)),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                  decoration: BoxDecoration(
                                                    color: matched ? const Color(0xFFE8F5E9) : const Color(0xFFFFEBEE),
                                                    borderRadius: BorderRadius.circular(6),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        matched ? Icons.check_circle : Icons.error,
                                                        color: matched ? const Color(0xFF2E7D32) : Colors.red,
                                                        size: 12,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        matched ? 'MATCHED' : 'NO MATCH',
                                                        style: TextStyle(
                                                          color: matched ? const Color(0xFF2E7D32) : Colors.red,
                                                          fontWeight: FontWeight.bold,
                                                          fontSize: 9,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 10),

                                            if (matched) ...[
                                              Container(
                                                padding: const EdgeInsets.all(8),
                                                decoration: BoxDecoration(
                                                  color: Colors.grey[50],
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: Row(
                                                  children: [
                                                    ClipRRect(
                                                      borderRadius: BorderRadius.circular(6),
                                                      child: item['matchedProduct']['image'] != null && item['matchedProduct']['image'].toString().isNotEmpty
                                                          ? Image.network(
                                                              item['matchedProduct']['image'],
                                                              width: 40,
                                                              height: 40,
                                                              fit: BoxFit.cover,
                                                            )
                                                          : const Icon(Icons.shopping_bag, size: 25, color: Colors.grey),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    Expanded(
                                                      child: Column(
                                                        crossAxisAlignment: CrossAxisAlignment.start,
                                                        children: [
                                                          Text(
                                                            item['matchedProduct']['name'] ?? '',
                                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                                          ),
                                                          Text(
                                                            '${item['matchedProduct']['weight']} • ৳${(item['matchedProduct']['price'] as num).toStringAsFixed(0)}',
                                                            style: TextStyle(color: Colors.grey[600], fontSize: 11),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ] else ...[
                                              if (alts.isNotEmpty) ...[
                                                const Text(
                                                  'Select Alternative matched product:',
                                                  style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.grey),
                                                ),
                                                const SizedBox(height: 6),
                                                Wrap(
                                                  spacing: 6,
                                                  runSpacing: 6,
                                                  children: alts.map<Widget>((alt) {
                                                    return ActionChip(
                                                      backgroundColor: Colors.white,
                                                      side: const BorderSide(color: Color(0xFF2E7D32)),
                                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                      label: Text(
                                                        '${alt['name']} - ৳${(alt['price'] as num).toStringAsFixed(0)}',
                                                        style: const TextStyle(color: Color(0xFF2E7D32), fontSize: 11, fontWeight: FontWeight.bold),
                                                      ),
                                                      onPressed: () {
                                                        setStateDialog(() {
                                                          item['matchedProduct'] = {
                                                            'id': alt['id'],
                                                            'name': alt['name'],
                                                            'image': alt['image'] ?? '',
                                                            'price': alt['price'],
                                                            'weight': alt['weight'] ?? '1 unit',
                                                          };
                                                        });
                                                      },
                                                    );
                                                  }).toList(),
                                                ),
                                              ] else ...[
                                                const Text(
                                                  'No direct alternatives found. Try manual builder.',
                                                  style: TextStyle(fontSize: 11, color: Colors.grey),
                                                ),
                                              ],
                                            ],
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),

                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.05),
                                      blurRadius: 10,
                                      offset: const Offset(0, -4),
                                    )
                                  ],
                                  borderRadius: const BorderRadius.only(
                                    topLeft: Radius.circular(20),
                                    topRight: Radius.circular(20),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.grey[700],
                                          side: BorderSide(color: Colors.grey[300]!),
                                          minimumSize: const Size(0, 48),
                                        ),
                                        onPressed: () {
                                          setStateDialog(() {
                                            results = null;
                                            pickedImage = null;
                                            isDemoScan = false;
                                          });
                                        },
                                        child: const Text('RE-SCAN'),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      flex: 2,
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF2E7D32),
                                          foregroundColor: Colors.white,
                                          minimumSize: const Size(0, 48),
                                        ),
                                        onPressed: () {
                                          final matchedItems = results!
                                              .where((r) => r['matchedProduct'] != null)
                                              .map<Map<String, dynamic>>((r) => {
                                                    'id': r['matchedProduct']['id'],
                                                    'name': r['matchedProduct']['name'],
                                                    'image': r['matchedProduct']['image'],
                                                    'price': r['matchedProduct']['price'],
                                                    'weight': r['matchedProduct']['weight'],
                                                    'quantity': 1,
                                                  })
                                              .toList();

                                          if (matchedItems.isEmpty) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(content: Text('No matched products to save! Select alternatives first.')),
                                            );
                                            return;
                                          }

                                          Navigator.pop(context);
                                          _createTemplate(templateName.trim(), matchedItems);
                                        },
                                        child: const Text('SAVE TEMPLATE', style: TextStyle(fontWeight: FontWeight.bold)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildBazaarTab() {
    if (_isBazaarLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    final isLoggedIn = Provider.of<AuthProvider>(context, listen: false).isAuthenticated;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF2E7D32), Color(0xFF66BB6A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF2E7D32).withOpacity(0.15),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                )
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.calendar_month, color: Colors.white, size: 24),
                    SizedBox(width: 8),
                    Text(
                      'Monthly Bazaar Hub',
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Automate your monthly groceries! Save templates and schedule automated recurring deliveries.',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 16),
                if (isLoggedIn) ...[
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF2E7D32),
                      minimumSize: const Size(double.infinity, 45),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: _showAIUploadDialog,
                    icon: const Icon(Icons.auto_awesome, color: Colors.orange, size: 18),
                    label: const Text(
                      'Scan List (AI Powered)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {
                          if (!isLoggedIn) {
                            context.push('/login?from=${Uri.encodeComponent('/?tab=bazaar')}');
                          } else {
                            _showCreateFromCartDialog();
                          }
                        },
                        icon: const Icon(Icons.shopping_cart_checkout, size: 14),
                        label: const Text('Save Active Cart', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {
                          if (!isLoggedIn) {
                            context.push('/login?from=${Uri.encodeComponent('/?tab=bazaar')}');
                          } else {
                            _showManualBuildDialog();
                          }
                        },
                        icon: const Icon(Icons.add_shopping_cart, size: 14),
                        label: const Text('Manual Build', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Saved Templates Title
          const Text(
            'My Saved Bazaars',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E291B)),
          ),
          const SizedBox(height: 12),

          if (!isLoggedIn)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_outline, size: 70, color: Colors.grey[300]),
                    const SizedBox(height: 16),
                    Text(
                      'Unlock Monthly Bazaar',
                      style: TextStyle(fontSize: 16, color: Colors.grey[800], fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Log in to save templates, schedule recurring deliveries, and automate your shopping list.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Colors.grey[500], height: 1.4),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () => context.push('/login?from=${Uri.encodeComponent('/?tab=bazaar')}'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2E7D32),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Login or Register', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            )
          else if (_templates.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.calendar_today_outlined, size: 70, color: Colors.grey[300]),
                    const SizedBox(height: 16),
                    Text(
                      'No bazaar templates yet.',
                      style: TextStyle(fontSize: 15, color: Colors.grey[600], fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Build one manually or save your active shopping cart.',
                      style: TextStyle(fontSize: 12, color: Colors.grey[400]),
                    ),
                  ],
                ),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _templates.length,
              itemBuilder: (context, index) {
                final tpl = _templates[index];
                final tplId = tpl['_id'] ?? '';
                final name = tpl['name'] ?? 'Unnamed Bazaar';
                final items = tpl['items'] as List<dynamic>? ?? [];

                final double totalCost = items.fold(0.0, (sum, item) {
                  return sum + ((item['price'] as num).toDouble() * (item['quantity'] as num).toInt());
                });

                final sub = _subscriptions.firstWhere(
                  (s) => s['templateId'] == tplId,
                  orElse: () => null,
                );
                final String currentFreq = sub != null ? sub['frequency'] ?? 'None' : 'None';

                String nextDeliveryFormatted = '';
                if (sub != null && sub['nextDeliveryDate'] != null) {
                  try {
                    final dt = DateTime.parse(sub['nextDeliveryDate']).toLocal();
                    nextDeliveryFormatted = '${dt.day}/${dt.month}/${dt.year}';
                  } catch (e) {
                    nextDeliveryFormatted = sub['nextDeliveryDate'].toString();
                  }
                }

                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 1,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Card Header
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E291B)),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${items.length} Items • Est. Total: ৳${totalCost.toStringAsFixed(0)}',
                                    style: TextStyle(color: Colors.grey[600], fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.red),
                              onPressed: () {
                                showDialog(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: const Text('Delete Template'),
                                    content: const Text('Are you sure you want to delete this monthly bazaar template and its subscription?'),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(context),
                                        child: const Text('CANCEL'),
                                      ),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
                                        onPressed: () {
                                          Navigator.pop(context);
                                          _deleteTemplate(tplId);
                                        },
                                        child: const Text('DELETE'),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        const Divider(height: 20),

                        // Horizontal preview list
                        const Text(
                          'Items Preview',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.grey),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 75,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: items.length,
                            itemBuilder: (context, idx) {
                              final item = items[idx];
                              return Container(
                                width: 55,
                                margin: const EdgeInsets.only(right: 10),
                                child: Column(
                                  children: [
                                    Container(
                                      width: 45,
                                      height: 45,
                                      decoration: BoxDecoration(
                                        color: Colors.grey[100],
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: item['image'] != null && item['image'].toString().isNotEmpty
                                            ? Image.network(
                                                item['image'],
                                                fit: BoxFit.cover,
                                                errorBuilder: (context, err, stack) => const Icon(Icons.shopping_bag, size: 20, color: Colors.grey),
                                              )
                                            : const Icon(Icons.shopping_bag, size: 20, color: Colors.grey),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'x${item['quantity']}',
                                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                        const Divider(height: 20),

                        // Subscription controller dropdown
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.repeat, size: 18, color: Color(0xFF2E7D32)),
                                SizedBox(width: 6),
                                Text(
                                  'Delivery Auto-Schedule:',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            DropdownButton<String>(
                              value: currentFreq,
                              underline: Container(),
                              icon: const Icon(Icons.arrow_drop_down, color: Color(0xFF2E7D32)),
                              style: const TextStyle(color: Color(0xFF2E7D32), fontWeight: FontWeight.bold, fontSize: 13),
                              items: const [
                                DropdownMenuItem(value: 'None', child: Text('Do Not Deliver')),
                                DropdownMenuItem(value: 'Weekly', child: Text('Deliver Weekly')),
                                DropdownMenuItem(value: 'Every 15 Days', child: Text('Deliver Every 15 Days')),
                                DropdownMenuItem(value: 'Monthly', child: Text('Deliver Monthly')),
                              ],
                              onChanged: (newFreq) {
                                if (newFreq != null) {
                                  _updateSubscription(tplId, newFreq);
                                }
                              },
                            ),
                          ],
                        ),
                        if (sub != null && nextDeliveryFormatted.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Next Scheduled Delivery: $nextDeliveryFormatted',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.orange),
                          ),
                        ],
                        const SizedBox(height: 12),

                        // Action Buttons
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF2E7D32),
                                  side: const BorderSide(color: Color(0xFF2E7D32)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => _addTemplateToCart(items),
                                icon: const Icon(Icons.add_shopping_cart, size: 16),
                                label: const Text('Add All to Cart'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF2E7D32),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () {
                                  _addTemplateToCart(items);
                                  setState(() {
                                    _currentIndex = 1; // Switch to Cart tab
                                  });
                                },
                                icon: const Icon(Icons.flash_on, size: 16),
                                label: const Text('Order Now'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
