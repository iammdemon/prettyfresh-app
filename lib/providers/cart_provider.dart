import 'package:flutter/material.dart';

class CartItem {
  final String productId;
  final String name;
  final String imageUrl;
  final double price;
  final String weight;
  int quantity;

  CartItem({
    required this.productId,
    required this.name,
    required this.imageUrl,
    required this.price,
    required this.weight,
    required this.quantity,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': productId,
      'name': name,
      'image': imageUrl,
      'price': price,
      'weight': weight,
      'quantity': quantity,
    };
  }
}

class CartProvider with ChangeNotifier {
  final Map<String, CartItem> _items = {};

  Map<String, CartItem> get items => {..._items};

  int get itemCount {
    int total = 0;
    _items.forEach((key, item) {
      total += item.quantity;
    });
    return total;
  }

  double get subtotal {
    double total = 0.0;
    _items.forEach((key, item) {
      total += item.price * item.quantity;
    });
    return total;
  }

  double get deliveryFee => 2.00;

  double get total => subtotal + deliveryFee;

  void addItem({
    required String productId,
    required String name,
    required String imageUrl,
    required double price,
    required String weight,
    required int quantity,
  }) {
    final cartKey = '${productId}_$weight';
    if (_items.containsKey(cartKey)) {
      _items[cartKey]!.quantity += quantity;
    } else {
      _items[cartKey] = CartItem(
        productId: productId,
        name: name,
        imageUrl: imageUrl,
        price: price,
        weight: weight,
        quantity: quantity,
      );
    }
    notifyListeners();
  }

  void updateQuantity(String cartKey, int quantity) {
    if (_items.containsKey(cartKey)) {
      if (quantity <= 0) {
        _items.remove(cartKey);
      } else {
        _items[cartKey]!.quantity = quantity;
      }
      notifyListeners();
    }
  }

  void removeItem(String cartKey) {
    if (_items.containsKey(cartKey)) {
      _items.remove(cartKey);
      notifyListeners();
    }
  }

  void clearCart() {
    _items.clear();
    notifyListeners();
  }
}
