import 'package:offline_retry_queue/offline_retry_queue.dart';

Future<void> main() async {
  final q = OfflineRetryQueue(
    store: InMemoryQueueStore(),
    execute: (i) async {},
  );
  await q.enqueue('order-42', {'total': 99});
  await q.processDue();
}
