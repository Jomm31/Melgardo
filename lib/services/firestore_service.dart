// lib/services/firestore_service.dart
//
// Single entry point for all app data. When Firebase is configured it talks to
// Cloud Firestore; otherwise it falls back to an in-memory Demo Mode store so
// every screen keeps working before `flutterfire configure` is run.
//
// Firestore layout:
//   products/{productId}                 catalog (stock, rating, reviewCount…)
//   products/{productId}/reviews/{id}    buyer reviews
//   users/{uid}                          profile (fullName, email, role…)
//   users/{uid}/cart/{productId}         persisted shopping cart
//   orders/{orderId}                     orders with courier + waybill
//   settings/store                       GCash number, account name, QR

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../config/app_config.dart';
import '../data/mock_products.dart';
import '../data/seed_reviews.dart';
import '../models/app_user.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/review.dart';
import '../models/shipping_address.dart';
import '../models/store_settings.dart';
import '../providers/cart_provider.dart';
import '../utils/app_exception.dart';
import 'firebase_bootstrap.dart';

class FirestoreService {
  FirestoreService._();
  static final FirestoreService instance = FirestoreService._();

  bool get isLive => FirebaseBootstrap.isConfigured;

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _products =>
      _db.collection('products');
  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');
  CollectionReference<Map<String, dynamic>> get _orders =>
      _db.collection('orders');
  DocumentReference<Map<String, dynamic>> get _storeSettings =>
      _db.collection('settings').doc('store');

  final _LocalStore _local = _LocalStore();

  static double roundRating(double value) => (value * 10).round() / 10;

  // ───────────────────────────── PRODUCTS ─────────────────────────────

  Stream<List<Product>> streamProducts() {
    if (!isLive) return _local.watch(() => _local.products.values.toList());
    return _products.snapshots().map((snap) {
      final list = snap.docs
          .map((d) => Product.fromMap(d.id, d.data()))
          .toList();
      list.sort((a, b) => a.id.compareTo(b.id));
      return list;
    });
  }

  Stream<Product?> streamProduct(String productId) {
    if (!isLive) return _local.watch(() => _local.products[productId]);
    return _products
        .doc(productId)
        .snapshots()
        .map(
          (d) => d.exists && d.data() != null
              ? Product.fromMap(d.id, d.data()!)
              : null,
        );
  }

  /// Seeds the Melgardo Davao catalog plus sample reviews when `products` is
  /// empty. Returns true when it wrote data. Needs admin rights under the
  /// recommended security rules.
  Future<bool> seedInitialProductsIfEmpty() async {
    if (!isLive) return false; // Demo Mode is pre-seeded in memory.
    final existing = await _products.limit(1).get();
    if (existing.docs.isNotEmpty) return false;

    final batch = _db.batch();
    for (final p in mockProducts) {
      batch.set(_products.doc(p.id), {
        ...p.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    var i = 0;
    for (final r in seedReviews) {
      final ref = _products
          .doc(r.productId)
          .collection('reviews')
          .doc('seed_${i++}');
      batch.set(ref, {
        'productId': r.productId,
        'userId': 'seed',
        'userName': r.userName,
        'rating': r.rating,
        'comment': r.comment,
        'orderId': null,
        'createdAt': Timestamp.fromDate(
          DateTime.now().subtract(Duration(days: r.daysAgo)),
        ),
      });
    }
    await batch.commit();
    return true;
  }

  /// Creates a product when [product.id] is empty, otherwise updates it.
  Future<String> saveProduct(Product product) async {
    if (!isLive) {
      final id = product.id.isEmpty ? _local.newId('mel') : product.id;
      final existing = _local.products[id];
      _local.products[id] = product.copyWith(
        id: id,
        rating: existing?.rating ?? product.rating,
        reviewCount: existing?.reviewCount ?? product.reviewCount,
      );
      _local.notify();
      return id;
    }
    if (product.id.isEmpty) {
      final ref = _products.doc();
      await ref.set({
        ...product.toMap(),
        'rating': 0,
        'reviewCount': 0,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return ref.id;
    }
    final data = product.toMap()
      ..remove('rating')
      ..remove('reviewCount');
    await _products.doc(product.id).set({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    return product.id;
  }

  /// Quick `+ / -` stock change from the admin panel (never below zero).
  Future<void> adjustStock(String productId, int delta) async {
    if (!isLive) {
      final p = _local.products[productId];
      if (p == null) return;
      _local.products[productId] = p.copyWith(
        stock: (p.stock + delta).clamp(0, 1 << 30),
      );
      _local.notify();
      return;
    }
    final ref = _products.doc(productId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final current = (snap.data()?['stock'] as num?)?.toInt() ?? 0;
      tx.update(ref, {'stock': (current + delta).clamp(0, 1 << 30)});
    });
  }

  Future<void> deleteProduct(String productId) async {
    if (!isLive) {
      _local.products.remove(productId);
      _local.notify();
      return;
    }
    await _products.doc(productId).delete();
  }

  // ───────────────────────────── REVIEWS ─────────────────────────────

  /// Reviews for one product, newest first.
  Stream<List<Review>> streamProductReviews(String productId) {
    if (!isLive) {
      return _local.watch(() {
        final list = [...?_local.reviews[productId]];
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      });
    }
    return _products
        .doc(productId)
        .collection('reviews')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => s.docs.map((d) => Review.fromMap(d.id, d.data())).toList());
  }

  /// Id for a new review: one review per user per product.
  static String reviewDocId(String userId) => 'user_$userId';

  /// The signed-in user's review of [productId], if they already rated it
  /// (from the product page or from an order).
  Future<Review?> findUserReview(String productId, String userId) async {
    if (!isLive) {
      for (final r in _local.reviews[productId] ?? const <Review>[]) {
        if (r.userId == userId) return r;
      }
      return null;
    }
    final snap = await _products
        .doc(productId)
        .collection('reviews')
        .where('userId', isEqualTo: userId)
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    final d = snap.docs.first;
    return Review.fromMap(d.id, d.data());
  }

  /// Saves the user's review of a product. Each user rates a product once:
  /// if they already did, this edits that review instead of adding another.
  /// The product's `rating` (1 decimal) and `reviewCount` are recalculated in
  /// the same transaction.
  Future<void> submitProductReview({
    required String productId,
    required String userId,
    required String userName,
    required int rating,
    required String comment,
    String? orderId,
  }) async {
    if (rating < 1 || rating > 5) {
      throw const AppException('Please choose a rating from 1 to 5 stars.');
    }
    final existing = await findUserReview(productId, userId);

    if (!isLive) {
      final product = _local.products[productId];
      if (product == null) throw const AppException('Product not found.');
      final list = _local.reviews.putIfAbsent(productId, () => []);
      if (existing != null) {
        final i = list.indexWhere((r) => r.id == existing.id);
        list[i] = existing.copyWith(
          rating: rating,
          comment: comment.trim(),
          updatedAt: DateTime.now(),
          keepReply: true,
        );
        final count = product.reviewCount < 1 ? 1 : product.reviewCount;
        _local.products[productId] = product.copyWith(
          rating: roundRating(
            ((product.rating * count - existing.rating + rating) / count).clamp(
              0,
              5,
            ),
          ),
        );
      } else {
        list.add(
          Review(
            id: reviewDocId(userId),
            productId: productId,
            userId: userId,
            userName: userName,
            rating: rating,
            comment: comment.trim(),
            createdAt: DateTime.now(),
            orderId: orderId,
          ),
        );
        final count = product.reviewCount + 1;
        _local.products[productId] = product.copyWith(
          reviewCount: count,
          rating: roundRating(
            (product.rating * product.reviewCount + rating) / count,
          ),
        );
      }
      if (orderId != null) {
        final idx = _local.orders.indexWhere((o) => o.id == orderId);
        if (idx >= 0) {
          final o = _local.orders[idx];
          _local.orders[idx] = o.copyWith(
            reviewedProductIds: {...o.reviewedProductIds, productId}.toList(),
          );
        }
      }
      _local.notify();
      return;
    }

    final productRef = _products.doc(productId);
    final reviewRef = productRef
        .collection('reviews')
        .doc(existing?.id ?? reviewDocId(userId));
    await _db.runTransaction((tx) async {
      final productSnap = await tx.get(productRef);
      final reviewSnap = await tx.get(reviewRef);
      if (!productSnap.exists) {
        throw const AppException('Product not found.');
      }
      final data = productSnap.data()!;
      final oldRating = (data['rating'] as num?)?.toDouble() ?? 0;
      final oldCount = (data['reviewCount'] as num?)?.toInt() ?? 0;

      if (reviewSnap.exists) {
        // Edit: same count, swap the old stars for the new ones.
        final previous = (reviewSnap.data()?['rating'] as num?)?.toInt() ?? 0;
        final count = oldCount < 1 ? 1 : oldCount;
        tx.update(reviewRef, {
          'rating': rating,
          'comment': comment.trim(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.update(productRef, {
          'rating': roundRating(
            ((oldRating * count - previous + rating) / count).clamp(0, 5),
          ),
        });
      } else {
        final newCount = oldCount + 1;
        tx.set(reviewRef, {
          'productId': productId,
          'userId': userId,
          'userName': userName,
          'rating': rating,
          'comment': comment.trim(),
          'orderId': orderId,
          'createdAt': FieldValue.serverTimestamp(),
        });
        tx.update(productRef, {
          'rating': roundRating((oldRating * oldCount + rating) / newCount),
          'reviewCount': newCount,
        });
      }
      if (orderId != null) {
        tx.update(_orders.doc(orderId), {
          'reviewedProductIds': FieldValue.arrayUnion([productId]),
        });
      }
    });
  }

  /// Every review across the catalog (admin moderation), newest first.
  /// Uses a collection-group query sorted client-side, so no index is needed.
  Stream<List<Review>> streamAllReviews() {
    if (!isLive) {
      return _local.watch(() {
        final all = _local.reviews.values.expand((l) => l).toList();
        all.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return all;
      });
    }
    return _db.collectionGroup('reviews').snapshots().map((s) {
      final list = s.docs.map((d) => Review.fromMap(d.id, d.data())).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// Saves (or clears, when [reply] is empty) the store owner's reply.
  Future<void> replyToReview({
    required String productId,
    required String reviewId,
    required String reply,
  }) async {
    final text = reply.trim();
    if (!isLive) {
      final list = _local.reviews[productId];
      final i = list?.indexWhere((r) => r.id == reviewId) ?? -1;
      if (i < 0) throw const AppException('Review not found.');
      list![i] = list[i].copyWith(
        adminReply: text.isEmpty ? null : text,
        adminRepliedAt: text.isEmpty ? null : DateTime.now(),
      );
      _local.notify();
      return;
    }
    await _products.doc(productId).collection('reviews').doc(reviewId).update({
      'adminReply': text.isEmpty ? null : text,
      'adminRepliedAt': text.isEmpty ? null : FieldValue.serverTimestamp(),
    });
  }

  /// Deletes a review and atomically recalculates the product's `rating`
  /// (1 decimal) and `reviewCount`.
  Future<void> deleteReview({
    required String productId,
    required String reviewId,
  }) async {
    double recompute(double rating, int count, int removed) {
      final newCount = count - 1;
      if (newCount <= 0) return 0;
      return roundRating(((rating * count - removed) / newCount).clamp(0, 5));
    }

    if (!isLive) {
      final list = _local.reviews[productId];
      final i = list?.indexWhere((r) => r.id == reviewId) ?? -1;
      if (i < 0) throw const AppException('Review not found.');
      final removed = list!.removeAt(i);
      final p = _local.products[productId];
      if (p != null) {
        _local.products[productId] = p.copyWith(
          rating: recompute(p.rating, p.reviewCount, removed.rating),
          reviewCount: (p.reviewCount - 1).clamp(0, 1 << 30),
        );
      }
      _local.notify();
      return;
    }

    final productRef = _products.doc(productId);
    final reviewRef = productRef.collection('reviews').doc(reviewId);
    await _db.runTransaction((tx) async {
      final reviewSnap = await tx.get(reviewRef);
      final productSnap = await tx.get(productRef);
      if (!reviewSnap.exists) throw const AppException('Review not found.');
      final removed = (reviewSnap.data()?['rating'] as num?)?.toInt() ?? 0;
      tx.delete(reviewRef);
      if (productSnap.exists) {
        final data = productSnap.data()!;
        final rating = (data['rating'] as num?)?.toDouble() ?? 0;
        final count = (data['reviewCount'] as num?)?.toInt() ?? 0;
        tx.update(productRef, {
          'rating': recompute(rating, count, removed),
          'reviewCount': (count - 1).clamp(0, 1 << 30),
        });
      }
    });
  }

  // ───────────────────────────── USERS ─────────────────────────────

  Stream<AppUser?> streamUser(String uid) {
    if (!isLive) return _local.watch(() => _local.users[uid]);
    return _users
        .doc(uid)
        .snapshots()
        .map(
          (d) => d.exists && d.data() != null
              ? AppUser.fromMap(d.id, d.data()!)
              : null,
        );
  }

  /// Creates `users/{uid}` (role: customer) when it does not exist yet.
  Future<void> ensureUserDocument({
    required String uid,
    required String fullName,
    required String email,
    String? photoUrl,
  }) async {
    if (!isLive) {
      _local.users.putIfAbsent(
        uid,
        () => AppUser(
          uid: uid,
          fullName: fullName,
          email: email,
          photoUrl: photoUrl,
          role: email.toLowerCase() == AppConfig.adminAuthEmail
              ? 'admin'
              : 'customer',
          createdAt: DateTime.now(),
        ),
      );
      _local.notify();
      return;
    }
    final ref = _users.doc(uid);
    // Transaction so a concurrent registration write is never overwritten.
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (snap.exists) return;
      tx.set(ref, {
        'uid': uid,
        'fullName': fullName,
        'email': email,
        'phone': '',
        'photoUrl': photoUrl,
        'role': 'customer',
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> updateUserProfile(
    String uid, {
    String? fullName,
    String? phone,
    String? photoUrl,
    ShippingAddress? savedAddress,
  }) async {
    if (!isLive) {
      final u = _local.users[uid];
      if (u == null) return;
      _local.users[uid] = u.copyWith(
        fullName: fullName,
        phone: phone,
        photoUrl: photoUrl,
        savedAddress: savedAddress,
      );
      _local.notify();
      return;
    }
    await _users.doc(uid).set({
      'fullName': ?fullName,
      'phone': ?phone,
      'photoUrl': ?photoUrl,
      if (savedAddress != null) 'savedAddress': savedAddress.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ───────────────────────────── CART ─────────────────────────────

  Future<List<CartItem>> loadCart(String uid) async {
    if (!isLive) {
      return (_local.carts[uid] ?? {}).values
          .map((c) => CartItem(product: c.product, quantity: c.quantity))
          .toList();
    }
    final snap = await _users.doc(uid).collection('cart').get();
    return snap.docs.map((d) {
      final data = d.data();
      final productMap = Map<String, dynamic>.from(
        (data['product'] as Map?) ?? const <String, dynamic>{},
      );
      return CartItem(
        product: Product.fromMap(d.id, productMap),
        quantity: (data['quantity'] as num?)?.toInt() ?? 1,
      );
    }).toList();
  }

  Future<void> saveCartItem(String uid, CartItem item) async {
    if (!isLive) {
      _local.carts.putIfAbsent(uid, () => {})[item.product.id] = CartItem(
        product: item.product,
        quantity: item.quantity,
      );
      return;
    }
    await _users.doc(uid).collection('cart').doc(item.product.id).set({
      'productId': item.product.id,
      'quantity': item.quantity,
      'product': item.product.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> removeCartItem(String uid, String productId) async {
    if (!isLive) {
      _local.carts[uid]?.remove(productId);
      return;
    }
    await _users.doc(uid).collection('cart').doc(productId).delete();
  }

  Future<void> clearCart(String uid) async {
    if (!isLive) {
      _local.carts[uid]?.clear();
      return;
    }
    final snap = await _users.doc(uid).collection('cart').get();
    final batch = _db.batch();
    for (final d in snap.docs) {
      batch.delete(d.reference);
    }
    await batch.commit();
  }

  // ───────────────────────────── ORDERS ─────────────────────────────

  /// Atomically creates the order, decrements stock for every item (failing
  /// if any item is short) and, when [clearCart] is true, empties the cart.
  Future<OrderModel> placeOrder(
    OrderModel draft, {
    required bool clearCart,
  }) async {
    if (draft.items.isEmpty) throw const AppException('Your order is empty.');

    if (!isLive) {
      for (final item in draft.items) {
        final p = _local.products[item.productId];
        if (p == null) {
          throw AppException('${item.name} is no longer available.');
        }
        if (p.stock < item.quantity) {
          throw AppException('Only ${p.stock} left of ${item.name}.');
        }
      }
      for (final item in draft.items) {
        final p = _local.products[item.productId]!;
        _local.products[item.productId] = p.copyWith(
          stock: p.stock - item.quantity,
        );
      }
      final order = draft.copyWith(id: _local.newId('ord'));
      _local.orders.insert(0, order);
      if (clearCart) _local.carts[draft.userId]?.clear();
      _local.notify();
      return order;
    }

    final orderRef = _orders.doc();
    await _db.runTransaction((tx) async {
      final refs = draft.items.map((i) => _products.doc(i.productId)).toList();
      final snaps = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final ref in refs) {
        snaps.add(await tx.get(ref));
      }
      for (var i = 0; i < draft.items.length; i++) {
        final item = draft.items[i];
        final snap = snaps[i];
        if (!snap.exists) {
          throw AppException('${item.name} is no longer available.');
        }
        final stock = (snap.data()?['stock'] as num?)?.toInt() ?? 0;
        if (stock < item.quantity) {
          throw AppException('Only $stock left of ${item.name}.');
        }
      }
      for (var i = 0; i < draft.items.length; i++) {
        final stock = (snaps[i].data()?['stock'] as num?)?.toInt() ?? 0;
        tx.update(refs[i], {'stock': stock - draft.items[i].quantity});
      }
      tx.set(orderRef, {
        ...draft.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (clearCart) {
        for (final item in draft.items) {
          tx.delete(
            _users.doc(draft.userId).collection('cart').doc(item.productId),
          );
        }
      }
    });
    return draft.copyWith(id: orderRef.id);
  }

  Stream<List<OrderModel>> streamUserOrders(String uid) {
    if (!isLive) {
      return _local.watch(
        () => _local.orders.where((o) => o.userId == uid).toList(),
      );
    }
    // Sorted client-side so no composite index is required.
    return _orders.where('userId', isEqualTo: uid).snapshots().map((s) {
      final list = s.docs
          .map((d) => OrderModel.fromMap(d.id, d.data()))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Stream<List<OrderModel>> streamAllOrders() {
    if (!isLive) return _local.watch(() => List.of(_local.orders));
    return _orders
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (s) => s.docs.map((d) => OrderModel.fromMap(d.id, d.data())).toList(),
        );
  }

  Future<void> updateOrderStatus(String orderId, String status) async {
    if (!isLive) {
      final idx = _local.orders.indexWhere((o) => o.id == orderId);
      if (idx >= 0) {
        _local.orders[idx] = _local.orders[idx].copyWith(status: status);
        _local.notify();
      }
      return;
    }
    await _orders.doc(orderId).update({
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Admin: set the payment status (e.g. after checking a GCash receipt).
  Future<void> updatePaymentStatus(String orderId, String paymentStatus) async {
    if (!isLive) {
      final idx = _local.orders.indexWhere((o) => o.id == orderId);
      if (idx >= 0) {
        _local.orders[idx] = _local.orders[idx].copyWith(
          paymentStatus: paymentStatus,
        );
        _local.notify();
      }
      return;
    }
    await _orders.doc(orderId).update({
      'paymentStatus': paymentStatus,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Customer: upload (or re-upload) the GCash receipt for an order. The
  /// payment goes back to "Pending Verification" for the admin to check.
  Future<void> submitPaymentProof(String orderId, String proofUrl) async {
    if (!isLive) {
      final idx = _local.orders.indexWhere((o) => o.id == orderId);
      if (idx >= 0) {
        _local.orders[idx] = _local.orders[idx].copyWith(
          paymentProofUrl: proofUrl,
          paymentStatus: PaymentStatus.pendingVerification,
        );
        _local.notify();
      }
      return;
    }
    await _orders.doc(orderId).update({
      'paymentProofUrl': proofUrl,
      'paymentStatus': PaymentStatus.pendingVerification,
    });
  }

  // ───────────────────────────── STORE SETTINGS ─────────────────────────────

  Stream<StoreSettings> streamStoreSettings() {
    if (!isLive) return _local.watch(() => _local.settings);
    return _storeSettings.snapshots().map(
      (d) => StoreSettings.fromMap(d.data()),
    );
  }

  /// Admin: save the GCash number, account name and QR image.
  Future<void> saveStoreSettings(StoreSettings settings) async {
    if (!isLive) {
      _local.settings = settings;
      _local.notify();
      return;
    }
    await _storeSettings.set({
      ...settings.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}

/// In-memory data used in Demo Mode (no Firebase configured).
class _LocalStore {
  _LocalStore() {
    for (final p in mockProducts) {
      products[p.id] = p;
    }
    var i = 0;
    for (final r in seedReviews) {
      reviews
          .putIfAbsent(r.productId, () => [])
          .add(
            Review(
              id: 'seed_${i++}',
              productId: r.productId,
              userId: 'seed',
              userName: r.userName,
              rating: r.rating,
              comment: r.comment,
              createdAt: DateTime.now().subtract(Duration(days: r.daysAgo)),
            ),
          );
    }
  }

  final Map<String, Product> products = {};
  final Map<String, List<Review>> reviews = {};
  final Map<String, AppUser> users = {};
  final Map<String, Map<String, CartItem>> carts = {};
  final List<OrderModel> orders = [];

  /// Sample GCash details so checkout works in Demo Mode.
  StoreSettings settings = const StoreSettings(
    gcashNumber: '0917 123 4567',
    gcashAccountName: 'MelgardoStyle (Demo)',
  );

  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _counter = 0;

  void notify() => _changes.add(null);

  String newId(String prefix) =>
      '$prefix-${DateTime.now().millisecondsSinceEpoch}${_counter++}';

  Stream<T> watch<T>(T Function() read) async* {
    yield read();
    await for (final _ in _changes.stream) {
      yield read();
    }
  }
}
