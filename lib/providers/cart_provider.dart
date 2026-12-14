// lib/providers/cart_provider.dart
//
// Local cart state that mirrors itself to Firestore `users/{uid}/cart` for the
// signed-in user (or to the in-memory store in Demo Mode).

import 'package:flutter/foundation.dart';

import '../models/order.dart';
import '../models/product.dart';
import '../services/firestore_service.dart';

class CartItem {
  final Product product;
  int quantity;

  CartItem({required this.product, this.quantity = 1});

  double get lineTotal => product.price * quantity;

  OrderItem toOrderItem() => OrderItem(
    productId: product.id,
    name: product.name,
    category: product.category,
    imageUrl: product.imageUrl,
    price: product.price,
    quantity: quantity,
  );
}

class CartProvider extends ChangeNotifier {
  CartProvider({FirestoreService? firestore})
    : _fs = firestore ?? FirestoreService.instance;

  final FirestoreService _fs;
  final Map<String, CartItem> _items = {};
  String? _uid;
  bool _loading = false;

  bool get isLoading => _loading;

  Map<String, CartItem> get items => Map.unmodifiable(_items);

  List<CartItem> get itemList => _items.values.toList();

  int get totalItemCount {
    return _items.values.fold(0, (sum, item) => sum + item.quantity);
  }

  double get subtotal {
    return _items.values.fold(
      0.0,
      (sum, item) => sum + item.product.price * item.quantity,
    );
  }

  bool containsProduct(String productId) => _items.containsKey(productId);

  /// Called whenever the signed-in user changes. Loads that user's cart.
  Future<void> attachUser(String? uid) async {
    if (uid == _uid) return;
    _uid = uid;
    _items.clear();
    if (uid == null) {
      notifyListeners();
      return;
    }
    _loading = true;
    notifyListeners();
    try {
      final saved = await _fs.loadCart(uid);
      if (_uid != uid) return; // user switched meanwhile
      for (final item in saved) {
        _items[item.product.id] = item;
      }
    } catch (e) {
      debugPrint('[Melgardo] Could not load cart: $e');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  int _maxFor(Product p) => p.stock > 0 ? p.stock : 1 << 30;

  void addItem(Product product, {int quantity = 1}) {
    final existing = _items[product.id];
    if (existing != null) {
      existing.quantity = (existing.quantity + quantity).clamp(
        1,
        _maxFor(product),
      );
    } else {
      _items[product.id] = CartItem(
        product: product,
        quantity: quantity.clamp(1, _maxFor(product)),
      );
    }
    _persist(product.id);
    notifyListeners();
  }

  void removeItem(String productId) {
    _items.remove(productId);
    _persist(productId);
    notifyListeners();
  }

  void increment(String productId) {
    final item = _items[productId];
    if (item != null && item.quantity < _maxFor(item.product)) {
      item.quantity++;
      _persist(productId);
      notifyListeners();
    }
  }

  void decrement(String productId) {
    if (_items.containsKey(productId)) {
      if (_items[productId]!.quantity <= 1) {
        _items.remove(productId);
      } else {
        _items[productId]!.quantity--;
      }
      _persist(productId);
      notifyListeners();
    }
  }

  /// Clears local state. The order transaction already deletes the Firestore
  /// cart, so pass [syncRemote] = false after checkout.
  void clearCart({bool syncRemote = true}) {
    _items.clear();
    final uid = _uid;
    if (syncRemote && uid != null) {
      _fs.clearCart(uid).catchError((Object e) {
        debugPrint('[Melgardo] Could not clear cart: $e');
      });
    } else if (!_fs.isLive && uid != null) {
      _fs.clearCart(uid);
    }
    notifyListeners();
  }

  void _persist(String productId) {
    final uid = _uid;
    if (uid == null) return;
    final item = _items[productId];
    final Future<void> op = item == null
        ? _fs.removeCartItem(uid, productId)
        : _fs.saveCartItem(uid, item);
    op.catchError((Object e) {
      debugPrint('[Melgardo] Cart sync failed: $e');
    });
  }
}
