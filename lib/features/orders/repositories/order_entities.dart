/// Immutable, and equal by value: two reads that answer the same order answer
/// equal orders, so whatever compares them sees nothing new.
library;

import 'package:fast_immutable_collections/fast_immutable_collections.dart';

extension type const OrderEntityId(String value) implements String {}

extension type const ItemEntityId(String value) implements String {}

class const ItemEntity({
  required final ItemEntityId id,
  required final String productId,
  required final int quantity,
}) {
  @override
  bool operator ==(Object other) =>
      other is ItemEntity &&
      other.id == id &&
      other.productId == productId &&
      other.quantity == quantity;

  @override
  int get hashCode => Object.hash(id, productId, quantity);
}

class OrderEntity {
  /// Takes its own copy of [itemEntities], so the list it was built from can
  /// change without changing the order.
  OrderEntity({
    required this.id,
    required this.userId,
    required Iterable<ItemEntity> itemEntities,
  }) : itemEntities = IList(itemEntities);

  final OrderEntityId id;
  final String userId;
  final IList<ItemEntity> itemEntities;

  /// This order without the item under [itemId].
  OrderEntity withoutItem(ItemEntityId itemId) => OrderEntity(
    id: id,
    userId: userId,
    itemEntities: itemEntities.where((item) => item.id != itemId),
  );

  @override
  bool operator ==(Object other) =>
      other is OrderEntity &&
      other.id == id &&
      other.userId == userId &&
      other.itemEntities == itemEntities;

  @override
  int get hashCode => Object.hash(id, userId, itemEntities);
}
