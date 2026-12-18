library;

import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'order_entities.dart';
import 'orders_gateway.dart';
import 'orders_service/orders_service.dart';

typedef _OrdersChange = IList<OrderEntity> Function(IList<OrderEntity> orders);

/// Holds the orders as an [IList]: nothing that reads them can change them, and
/// a read that answers the same orders holds equal ones, so nothing that
/// watches them is told of a change.
class OrdersRepository extends AsyncNotifier<IList<OrderEntity>> {
  /// The orders the changes are held on top of.
  IList<OrderEntity> _base = const IListConst([]);

  /// The orders this repository put there itself, last time it did.
  IList<OrderEntity> _held = const IListConst([]);

  /// The changes held on top of [_base], in the order they were asked for. A
  /// write that fails drops its own and the rest are held again: putting back
  /// a snapshot would take back the changes of the writes still in flight.
  final _changes = <Object, _OrdersChange>{};

  /// The writes that have landed, whose changes stay held until a read asked
  /// for after they landed answers: a read asked for before answers without
  /// them.
  final _landed = <Object>{};

  @override
  Future<IList<OrderEntity>> build() async {
    final read = ref;
    final landed = {..._landed};
    final orders = (await ref.watch(ordersServiceProvider).getOrders()).lock;
    if (!read.mounted) {
      // A read asked for after this one has taken its place.
      return orders;
    }
    // The writes that landed before this read was asked for are in what it
    // answered. The rest may not be, so their changes are held on top of it.
    for (final token in landed) {
      _changes.remove(token);
      _landed.remove(token);
    }
    _base = orders;
    _held = _changed();
    return _held;
  }

  void dropOrders() {
    // The changes were asked for on the orders dropped, and go with them.
    _changes.clear();
    _landed.clear();
    state = const AsyncData(IListConst([]));
  }

  void _hold(IList<OrderEntity> orders) {
    _held = orders;
    state = AsyncData(orders);
  }

  IList<OrderEntity> _changed() =>
      _changes.values.fold(_base, (orders, change) => change(orders));

  Future<void> _write(
    OrdersWrite write, {
    required _OrdersChange optimistically,
    required Future<void> Function(OrdersGateway gateway) asking,
  }) async {
    final orders = state.requireValue;
    if (!identical(orders, _held)) {
      // Orders something other than a write or a read put there — a drop. They
      // are what the changes from here are held on top of.
      _changes.clear();
      _landed.clear();
      _base = orders;
    }

    final token = Object();
    final inFlight = ref.read(ordersRepositoryWritesInFlightProvider.notifier);
    inFlight.started();
    _changes[token] = optimistically;
    _hold(_changed());
    try {
      await asking(ref.read(ordersServiceProvider));
      _landed.add(token);
    } on Object {
      // A change a drop has taken with it has nothing left to put back.
      if (_changes.remove(token) != null) {
        _hold(_changed());
      }
      ref.read(ordersRepositoryFailedWriteProvider.notifier).failed((
        write: write,
        token: token,
      ));
      rethrow;
    } finally {
      inFlight.finished();
    }
    // A read started while other writes are in flight is followed by another
    // when the last of them lands, so it would be asked for in vain. Only the
    // write that finishes last reads.
    if (ref.read(ordersRepositoryWritesInFlightProvider) == 0) {
      ref.invalidateSelf();
    }
  }

  Future<void> deleteOrder(OrderEntityId orderId) => _write(
    OrdersWrite.deleteOrder,
    optimistically: (orders) =>
        orders.removeWhere((order) => order.id == orderId),
    asking: (gateway) => gateway.deleteOrder(orderId),
  );

  Future<void> deleteItem(OrderEntityId orderId, ItemEntityId itemId) => _write(
    OrdersWrite.deleteItem,
    optimistically: (orders) => [
      for (final order in orders)
        if (order.id == orderId) order.withoutItem(itemId) else order,
    ].lock,
    asking: (gateway) => gateway.deleteItem(orderId, itemId),
  );
}

final deleteOrderMutation = Mutation<void>();
final deleteOrderItemMutation = Mutation<void>();

final ordersRepositoryProvider =
    AsyncNotifierProvider<OrdersRepository, IList<OrderEntity>>(
      OrdersRepository.new,
    );

class OrdersRepositoryWritesInFlight extends Notifier<int> {
  @override
  int build() => 0;

  void started() => state = state + 1;

  void finished() => state = state - 1;
}

final ordersRepositoryWritesInFlightProvider =
    NotifierProvider<OrdersRepositoryWritesInFlight, int>(
      OrdersRepositoryWritesInFlight.new,
    );

enum OrdersWrite { deleteOrder, deleteItem }

/// A write that failed, and a token of its own: two failures of the same write
/// are still two failures.
typedef OrdersFailedWrite = ({OrdersWrite write, Object token});

/// The write that failed last.
///
/// A failure outlives whatever asked for the write — an optimistic delete takes
/// the widget that asked off the screen before the resource answers — so it is
/// kept as state here, where a driver reacts to it.
class OrdersRepositoryFailedWrite extends Notifier<OrdersFailedWrite?> {
  @override
  OrdersFailedWrite? build() => null;

  void failed(OrdersFailedWrite write) => state = write;
}

final ordersRepositoryFailedWriteProvider =
    NotifierProvider<OrdersRepositoryFailedWrite, OrdersFailedWrite?>(
      OrdersRepositoryFailedWrite.new,
    );
