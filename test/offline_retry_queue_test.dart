import 'package:offline_retry_queue/offline_retry_queue.dart';
import 'package:test/test.dart';

void main() {
  test('backoff grows and caps', () {
    expect(backoffFor(0), const Duration(seconds: 1));
    expect(backoffFor(3), const Duration(seconds: 8));
    expect(backoffFor(30), const Duration(minutes: 5));
  });
  test('dedupe, retry, dead letter', () async {
    var calls = 0;
    final q = OfflineRetryQueue(
      store: InMemoryQueueStore(),
      maxAttempts: 2,
      execute: (i) async {
        calls++;
        throw Exception('offline');
      },
    );
    expect(await q.enqueue('k1', {'a': 1}), isTrue);
    expect(await q.enqueue('k1', {'a': 1}), isFalse);
    await q.processDue();
    await q.processDue(now: DateTime.now().add(const Duration(days: 1)));
    expect(calls, 2);
    expect(q.deadLetters.length, 1);
  });
  test('json round trip', () {
    final item = QueueItem(idempotencyKey: 'k', payload: {'x': 2});
    expect(QueueItem.fromJson(item.toJson()).payload['x'], 2);
  });
}
