/// Offline retry queue with idempotency and backoff.
library;

import 'dart:math' as math;

enum QueueItemStatus { pending, done, dead }

class QueueItem {
  QueueItem({
    required this.idempotencyKey,
    required this.payload,
    DateTime? createdAt,
    this.attempts = 0,
    DateTime? nextAttemptAt,
    this.status = QueueItemStatus.pending,
  })  : createdAt = createdAt ?? DateTime.now(),
        nextAttemptAt = nextAttemptAt ?? createdAt ?? DateTime.now();
  final String idempotencyKey;
  final Map<String, Object?> payload;
  final DateTime createdAt;
  int attempts;
  DateTime nextAttemptAt;
  QueueItemStatus status;
  Map<String, Object?> toJson() => {
        'key': idempotencyKey,
        'payload': payload,
        'createdAt': createdAt.toIso8601String(),
        'attempts': attempts,
        'nextAttemptAt': nextAttemptAt.toIso8601String(),
        'status': status.name,
      };
  factory QueueItem.fromJson(Map<String, Object?> j) => QueueItem(
        idempotencyKey: j['key'] as String,
        payload: (j['payload'] as Map).cast<String, Object?>(),
        createdAt: DateTime.parse(j['createdAt'] as String),
        attempts: j['attempts'] as int,
        nextAttemptAt: DateTime.parse(j['nextAttemptAt'] as String),
        status: QueueItemStatus.values.byName(j['status'] as String),
      );
}

/// Exponential backoff with a cap: 1s, 2s, 4s ... up to [max].
Duration backoffFor(
  int attempt, {
  Duration base = const Duration(seconds: 1),
  Duration max = const Duration(minutes: 5),
}) {
  final ms = base.inMilliseconds * (1 << math.min(attempt, 20));
  return Duration(milliseconds: math.min(ms, max.inMilliseconds));
}

abstract interface class QueueStore {
  Future<List<QueueItem>> load();
  Future<void> save(List<QueueItem> items);
}

class InMemoryQueueStore implements QueueStore {
  List<QueueItem> _items = [];
  @override
  Future<List<QueueItem>> load() async => List.of(_items);
  @override
  Future<void> save(List<QueueItem> items) async => _items = List.of(items);
}

/// Queues actions while offline and replays them exactly once per
/// idempotency key when connectivity returns.
class OfflineRetryQueue {
  OfflineRetryQueue({
    required this.store,
    required this.execute,
    this.maxAttempts = 5,
  });
  final QueueStore store;
  final Future<void> Function(QueueItem item) execute;
  final int maxAttempts;
  final List<QueueItem> _items = [];
  List<QueueItem> get items => List.unmodifiable(_items);
  List<QueueItem> get deadLetters =>
      _items.where((i) => i.status == QueueItemStatus.dead).toList();

  Future<void> init() async {
    _items
      ..clear()
      ..addAll(await store.load());
  }

  /// Enqueues, ignoring duplicates with the same idempotency key.
  Future<bool> enqueue(String key, Map<String, Object?> payload) async {
    if (_items.any(
      (i) => i.idempotencyKey == key && i.status != QueueItemStatus.done,
    )) return false;
    _items.add(QueueItem(idempotencyKey: key, payload: payload));
    await store.save(_items);
    return true;
  }

  /// Processes all due items. Returns how many succeeded.
  Future<int> processDue({DateTime? now}) async {
    final at = now ?? DateTime.now();
    var ok = 0;
    for (final item in _items
        .where(
          (i) =>
              i.status == QueueItemStatus.pending &&
              !i.nextAttemptAt.isAfter(at),
        )
        .toList()) {
      try {
        await execute(item);
        item.status = QueueItemStatus.done;
        ok++;
      } catch (_) {
        item.attempts++;
        if (item.attempts >= maxAttempts) {
          item.status = QueueItemStatus.dead;
        } else {
          item.nextAttemptAt = at.add(backoffFor(item.attempts));
        }
      }
    }
    _items.removeWhere((i) => i.status == QueueItemStatus.done);
    await store.save(_items);
    return ok;
  }
}
