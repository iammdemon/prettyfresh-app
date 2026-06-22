import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';

class RiderDashboard extends StatefulWidget {
  const RiderDashboard({super.key});

  @override
  State<RiderDashboard> createState() => _RiderDashboardState();
}

class _RiderDashboardState extends State<RiderDashboard> {
  final ApiService _apiService = ApiService();
  List<dynamic> _orders = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchAssignedOrders();
  }

  Future<void> _fetchAssignedOrders() async {
    try {
      // In a real app we might pass `?riderId=...` but for now we just fetch orders to show functionality
      final response = await _apiService.get('/orders');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _orders = data['orders'] ?? [];
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _updateStatus(String orderId, String newStatus) async {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    try {
      final response = await _apiService.put('/orders', {
        'orderId': orderId,
        'status': newStatus,
        'riderId': user?['id'],
        'riderName': user?['name'],
        'riderPhone': user?['phone'],
      });
      if (!mounted) return;
      if (response.statusCode == 200) {
        _fetchAssignedOrders();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Status updated!')));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to update status')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = Provider.of<AuthProvider>(context).user;

    return Scaffold(
      appBar: AppBar(
        title: Text('Rider: ${user?['name'] ?? ''} 🛵'),
        backgroundColor: Colors.orange,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => Provider.of<AuthProvider>(context, listen: false).logout(),
          )
        ],
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : ListView.builder(
            itemCount: _orders.length,
            itemBuilder: (context, index) {
              final order = _orders[index];
              return Card(
                margin: const EdgeInsets.all(8),
                child: ListTile(
                  title: Text('Order #${order['orderId']}'),
                  subtitle: Text('${order['address']}\nTotal: \$${order['total']}'),
                  trailing: PopupMenuButton<String>(
                    onSelected: (val) => _updateStatus(order['orderId'], val),
                    itemBuilder: (context) => [
                      const PopupMenuItem(value: 'Accepted', child: Text('Accepted')),
                      const PopupMenuItem(value: 'Out for Delivery', child: Text('Out for Delivery')),
                      const PopupMenuItem(value: 'Delivered', child: Text('Delivered')),
                    ],
                  ),
                ),
              );
            },
          ),
    );
  }
}
