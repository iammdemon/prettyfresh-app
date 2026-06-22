import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../services/api_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final ApiService _apiService = ApiService();
  final _formKey = GlobalKey<FormState>();
  
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  
  String _paymentMethod = 'COD'; // 'COD' or 'Wallet'
  bool _isWalletLoading = false;
  double _walletBalance = 0.0;
  bool _isSubmitting = false;
  bool _isSuccess = false;
  String _createdOrderId = '';

  @override
  void initState() {
    super.initState();
    _prefillFields();
    _fetchWalletBalance();
  }

  void _prefillFields() {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    if (user != null) {
      _phoneController.text = user['phone'] ?? '';
      _addressController.text = user['address'] ?? '';
    }
  }

  Future<void> _fetchWalletBalance() async {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    if (user == null) return;

    setState(() => _isWalletLoading = true);
    try {
      final response = await _apiService.get('/user/wallet?email=${user['email']}');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _walletBalance = (data['walletBalance'] as num).toDouble();
          _isWalletLoading = false;
        });
      } else {
        setState(() => _isWalletLoading = false);
      }
    } catch (e) {
      setState(() => _isWalletLoading = false);
    }
  }

  Future<void> _autoDetectLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Location services are disabled.')));
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Location permissions are denied.')));
        return;
      }
    }
    
    if (permission == LocationPermission.deniedForever) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Location permissions are permanently denied.')));
      return;
    } 

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Detecting location...')));

    try {
      Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
      List<Placemark> placemarks = await placemarkFromCoordinates(position.latitude, position.longitude);
      
      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        String address = [place.street, place.subLocality, place.locality, place.country]
            .where((e) => e != null && e.isNotEmpty)
            .join(', ');
        
        setState(() {
          _addressController.text = address;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to get location. Try again.')));
    }
  }

  Future<void> _placeOrder() async {
    if (!_formKey.currentState!.validate()) return;

    final cart = Provider.of<CartProvider>(context, listen: false);
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    if (user == null) return;

    // Validate wallet balance if paying via wallet
    if (_paymentMethod == 'Wallet' && _walletBalance < cart.total) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Insufficient wallet balance. Please deposit funds or choose COD.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    // Generate unique order ID
    final orderId = 'PF-${DateTime.now().millisecondsSinceEpoch.toString().substring(5)}';

    try {
      // 1. If payment method is Wallet, deduct wallet balance first
      if (_paymentMethod == 'Wallet') {
        final walletRes = await _apiService.post('/user/wallet/transaction', {
          'email': user['email'],
          'amount': cart.total,
          'type': 'purchase',
          'description': 'Purchase for Order #$orderId',
        });

        if (walletRes.statusCode != 200) {
          final errData = jsonDecode(walletRes.body);
          throw Exception(errData['error'] ?? 'Wallet transaction failed.');
        }
      }

      // 2. Place Order
      final orderItemsJson = cart.items.values.map((item) => item.toJson()).toList();
      final orderRes = await _apiService.post('/orders', {
        'orderId': orderId,
        'customerName': user['name'] ?? 'Guest Customer',
        'customerEmail': user['email'],
        'customerPhone': _phoneController.text.trim(),
        'address': _addressController.text.trim(),
        'items': orderItemsJson,
        'subtotal': cart.subtotal,
        'deliveryFee': cart.deliveryFee,
        'total': cart.total,
        'status': 'Pending',
        'paymentMethod': _paymentMethod,
      });

      if (!mounted) return;
      if (orderRes.statusCode == 200) {
        // Success
        cart.clearCart();
        setState(() {
          _isSuccess = true;
          _createdOrderId = orderId;
          _isSubmitting = false;
        });
      } else {
        final errData = jsonDecode(orderRes.body);
        throw Exception(errData['error'] ?? 'Failed to place order.');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Checkout Error: ${e.toString().replaceAll('Exception: ', '')}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = Provider.of<CartProvider>(context);

    if (_isSuccess) {
      return _buildSuccessView();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Checkout 🛍️', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Delivery Details title
              const Text(
                'Delivery Address & Contact',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),

              // Address input
              TextFormField(
                controller: _addressController,
                decoration: const InputDecoration(
                  labelText: 'Delivery Address',
                  border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
                maxLines: 2,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please enter your shipping address';
                  }
                  return null;
                },
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _autoDetectLocation,
                  icon: const Icon(Icons.my_location, color: Color(0xFF2E7D32), size: 18),
                  label: const Text(
                    'Auto Detect Location',
                    style: TextStyle(color: Color(0xFF2E7D32), fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Phone input
              TextFormField(
                controller: _phoneController,
                decoration: const InputDecoration(
                  labelText: 'Contact Phone Number',
                  border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                keyboardType: TextInputType.phone,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please enter your contact number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 28),

              // Payment Method title
              const Text(
                'Payment Method',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),

              // COD Option
              Card(
                elevation: 0.5,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: RadioListTile<String>(
                  value: 'COD',
                  groupValue: _paymentMethod,
                  onChanged: (val) => setState(() => _paymentMethod = val!),
                  title: const Text('Cash on Delivery (COD)', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Pay when goods are delivered to your doorstep.'),
                  activeColor: Colors.green,
                ),
              ),
              const SizedBox(height: 8),

              // Wallet Option
              Card(
                elevation: 0.5,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: RadioListTile<String>(
                  value: 'Wallet',
                  groupValue: _paymentMethod,
                  onChanged: (val) => setState(() => _paymentMethod = val!),
                  title: const Text('PrettyFresh Digital Wallet', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: _isWalletLoading
                      ? const Text('Loading balance...')
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Pay instantly using your digital wallet balance.'),
                            const SizedBox(height: 4),
                            Text(
                              'Available Balance: ৳${_walletBalance.toStringAsFixed(2)}',
                              style: TextStyle(
                                color: _walletBalance >= cart.total ? Colors.green[800] : Colors.red[800],
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            if (_walletBalance < cart.total) ...[
                              const SizedBox(height: 2),
                              const Text(
                                'Insufficient funds. Please choose COD or deposit funds.',
                                style: TextStyle(color: Colors.red, fontSize: 11, fontWeight: FontWeight.w500),
                              ),
                            ]
                          ],
                        ),
                  activeColor: Colors.green,
                ),
              ),
              const SizedBox(height: 28),

              // Order Summary
              const Text(
                'Order Pricing Summary',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Card(
                elevation: 0,
                color: Colors.grey[50],
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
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
                          const Text('Delivery Charge', style: TextStyle(color: Colors.grey)),
                          Text('৳${cart.deliveryFee.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const Divider(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Total Amount', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                          Text(
                            '৳${cart.total.toStringAsFixed(2)}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Colors.green),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),

              // Submit button
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isSubmitting || (_paymentMethod == 'Wallet' && _walletBalance < cart.total)
                      ? null
                      : _placeOrder,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                  ),
                  child: _isSubmitting
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('CONFIRM & PLACE ORDER', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSuccessView() {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.check_circle_outline, size: 100, color: Colors.green),
              const SizedBox(height: 24),
              const Text(
                'Order Placed Successfully! 🎉',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'Thank you for ordering. Your Order ID is #$_createdOrderId. You can track its status in the Orders tab.',
                style: const TextStyle(fontSize: 15, color: Colors.black54),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () => context.go('/'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('BACK TO HOME', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
