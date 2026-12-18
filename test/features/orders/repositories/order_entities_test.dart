import 'package:cleanreactive/features/orders/repositories/order_entities.dart';
import 'package:flutter_test/flutter_test.dart';

import '../orders_factory.dart';

void main() {
  group('ItemEntity', () {
    test('equals an item holding the same values', () {
      final item = makeItem('item-1', productId: 'lamp', quantity: 2);
      final same = makeItem('item-1', productId: 'lamp', quantity: 2);

      expect(item, same);
      expect(item.hashCode, same.hashCode);
    });

    test('differs from an item differing in any value', () {
      final item = makeItem('item-1', productId: 'lamp', quantity: 2);

      expect(item, isNot(makeItem('item-2', productId: 'lamp', quantity: 2)));
      expect(item, isNot(makeItem('item-1', productId: 'desk', quantity: 2)));
      expect(item, isNot(makeItem('item-1', productId: 'lamp', quantity: 3)));
    });
  });

  group('OrderEntity', () {
    test('equals an order holding the same values, items and all', () {
      final order = makeOrder('order-1', items: [makeItem('item-1')]);
      final same = makeOrder('order-1', items: [makeItem('item-1')]);

      expect(
        order,
        same,
        reason: 'a read that answers the same order is the same order',
      );
      expect(order.hashCode, same.hashCode);
    });

    test('differs from an order differing in any value', () {
      final order = makeOrder(
        'order-1',
        userId: 'user-a',
        items: [makeItem('item-1')],
      );

      expect(
        order,
        isNot(
          makeOrder('order-2', userId: 'user-a', items: [makeItem('item-1')]),
        ),
      );
      expect(
        order,
        isNot(
          makeOrder('order-1', userId: 'user-b', items: [makeItem('item-1')]),
        ),
      );
      expect(
        order,
        isNot(
          makeOrder('order-1', userId: 'user-a', items: [makeItem('item-2')]),
        ),
      );
    });

    test('keeps its items apart from the list it was built from', () {
      final items = [makeItem('item-1')];
      final order = makeOrder('order-1', items: items);

      items.add(makeItem('item-2'));

      expect(itemIdsOf(order), ['item-1']);
    });

    test('changes nothing when its items are added to', () {
      final order = makeOrder('order-1', items: [makeItem('item-1')]);

      final added = order.itemEntities.add(makeItem('item-2'));

      expect([for (final item in added) item.id], ['item-1', 'item-2']);
      expect(itemIdsOf(order), [
        'item-1',
      ], reason: 'adding answers a new list, and the order keeps its own');
    });

    group('withoutItem', () {
      test('answers the order without that item, the rest in order', () {
        final order = makeOrder(
          'order-1',
          userId: 'user-a',
          items: [makeItem('item-1'), makeItem('item-2'), makeItem('item-3')],
        );

        final changed = order.withoutItem(const ItemEntityId('item-2'));

        expect(changed.id, 'order-1');
        expect(changed.userId, 'user-a');
        expect(itemIdsOf(changed), ['item-1', 'item-3']);
      });

      test('leaves the order it was asked of as it was', () {
        final order = makeOrder(
          'order-1',
          items: [makeItem('item-1'), makeItem('item-2')],
        );

        order.withoutItem(const ItemEntityId('item-1'));

        expect(itemIdsOf(order), ['item-1', 'item-2']);
      });
    });
  });
}

List<String> itemIdsOf(OrderEntity order) => [
  for (final item in order.itemEntities) item.id,
];
