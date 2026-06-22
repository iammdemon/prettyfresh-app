import re

with open(r'c:\Users\seomd\Downloads\prettyfresh_app\lib\screens\customer\home_screen.dart', 'r', encoding='utf-8') as f:
    content = f.read()

# 1. State variables
content = content.replace('List<dynamic> _products = [];', '''List<dynamic> _featuredProducts = [];
  List<dynamic> _bazaarProducts = [];
  int _currentPage = 1;
  bool _hasMoreProducts = true;
  bool _isFetchingMore = false;
  final ScrollController _scrollController = ScrollController();''')

# 2. _fetchProducts -> _fetchFeaturedProducts & _fetchBazaarProducts
fetch_products_old = '''  Future<void> _fetchProducts() async {
    setState(() => _isProductsLoading = true);
    try {
      print('DEBUG: Attempting to fetch products from /products');
      final response = await _apiService.get('/products');
      print('DEBUG: Products response status: ${response.statusCode}');
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print('DEBUG: Products fetched successfully. Count: ${data['products']?.length}');
        setState(() {
          _products = data['products'] ?? [];
          _isProductsLoading = false;
        });
      } else {
        print('DEBUG: Products API failed. Body: ${response.body}');
        setState(() => _isProductsLoading = false);
      }
    } catch (e) {
      print('DEBUG: Exception in _fetchProducts: $e');
      setState(() => _isProductsLoading = false);
    }
  }'''

fetch_products_new = '''  Future<void> _fetchFeaturedProducts({bool loadMore = false}) async {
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
  }'''

content = content.replace(fetch_products_old, fetch_products_new)

# 3. initState
init_old = '''    if (_currentIndex == 0) {
      _fetchProducts();'''
init_new = '''    _scrollController.addListener(() {
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
        if (!_isFetchingMore && _hasMoreProducts && !_isProductsLoading) {
          _fetchFeaturedProducts(loadMore: true);
        }
      }
    });
    if (_currentIndex == 0) {
      _fetchFeaturedProducts();
      _fetchBazaarProducts();'''
content = content.replace(init_old, init_new)

# 4. _buildShopTab filters
build_shop_old = '''    // Daily Bazaar products horizontal list
    final bazaarProducts = _products.where((p) => p['category'] == bazaarCatId).toList();

    // Featured products list (excl. daily bazaar deals)
    final featuredProducts = _products.where((p) {
      final matchesCategory = _selectedCategory == 'all'
          ? p['category'] != bazaarCatId
          : p['category'] == _selectedCategory;
      final matchesSearch = p['name']?.toLowerCase().contains(_searchQuery.toLowerCase()) ?? false;
      return matchesCategory && matchesSearch;
    }).toList();'''

build_shop_new = '''    // Daily Bazaar products horizontal list
    final bazaarProducts = _bazaarProducts;

    // Featured products list
    final featuredProducts = _featuredProducts;'''
content = content.replace(build_shop_old, build_shop_new)

# 5. Search Bar onChange and Category chips onTap
content = content.replace("""onChanged: (val) => setState(() => _searchQuery = val),""", """onChanged: (val) {
                setState(() => _searchQuery = val);
                _fetchFeaturedProducts();
              },""")

content = content.replace("""                onTap: () {
                  setState(() => _selectedCategory = 'all');
                },""", """                onTap: () {
                  setState(() => _selectedCategory = 'all');
                  _fetchFeaturedProducts();
                },""")

content = content.replace("""                        onTap: () {
                          setState(() => _selectedCategory = catId);
                        },""", """                        onTap: () {
                          setState(() => _selectedCategory = catId);
                          _fetchFeaturedProducts();
                        },""")


# 6. ScrollController on SingleChildScrollView
content = content.replace("""    return SingleChildScrollView(
      child: Column(""", """    return SingleChildScrollView(
      controller: _scrollController,
      child: Column(""")

# 7. Add loading indicator at the bottom of the grid
grid_end = """            ],
          ),
          const SizedBox(height: 80),
        ],"""
grid_end_new = """            ],
          ),
          if (_isFetchingMore)
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Center(child: CircularProgressIndicator(color: Color(0xFF2E7D32))),
            ),
          const SizedBox(height: 80),
        ],"""
content = content.replace(grid_end, grid_end_new)


# 8. _showManualBuildDialog
content = re.sub(r'final filtered = _products\.where\(\(p\) \{.*?\}\)\.toList\(\);', 'final filtered = _bazaarProducts;', content, flags=re.DOTALL)

# 9. _showAIUploadDialog
mock_old = '''          final tomato = _products.firstWhere((p) => (p['name'] as String? ?? '').toLowerCase().contains('tomato'), orElse: () => null);
          final spinach = _products.firstWhere((p) => (p['name'] as String? ?? '').toLowerCase().contains('spinach'), orElse: () => null);
          final gourd = _products.firstWhere((p) => (p['name'] as String? ?? '').toLowerCase().contains('gourd'), orElse: () => null);
          final lemon = _products.firstWhere((p) => (p['name'] as String? ?? '').toLowerCase().contains('lemon'), orElse: () => null);'''
mock_new = '''          final tomato = _featuredProducts.isNotEmpty ? _featuredProducts.first : null;
          final spinach = _featuredProducts.length > 1 ? _featuredProducts[1] : null;
          final gourd = null;
          final lemon = null;'''
content = content.replace(mock_old, mock_new)

with open(r'c:\Users\seomd\Downloads\prettyfresh_app\lib\screens\customer\home_screen.dart', 'w', encoding='utf-8') as f:
    f.write(content)
print('Done!')
