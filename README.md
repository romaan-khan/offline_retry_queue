# offline_retry_queue

[![pub package](https://img.shields.io/pub/v/offline_retry_queue.svg)](https://pub.dev/packages/offline_retry_queue) [![pub points](https://img.shields.io/pub/points/offline_retry_queue)](https://pub.dev/packages/offline_retry_queue/score) [![likes](https://img.shields.io/pub/likes/offline_retry_queue)](https://pub.dev/packages/offline_retry_queue)

**Offline actions that replay exactly once when you're back online.**

## Why

User taps Pay / Submit / Send with no connection. Either the action is lost, or your retry logic double-submits it when the network returns. Hand-rolled queues forget persistence, backoff and poison items.

## Features

- Idempotency keys — enqueueing the same action twice is a no-op
- Exponential backoff with cap (1s, 2s, 4s … 5 min)
- Dead-letter list after `maxAttempts` instead of infinite retry
- Persistence hooks — bring Hive, SQLite, SharedPreferences or a file
- JSON serialisation for every queue item
- Pure Dart, zero dependencies

## Installation

```yaml
dependencies:
  offline_retry_queue: ^0.1.1
```

```bash
flutter pub add offline_retry_queue
```

## Usage

```dart
import 'package:offline_retry_queue/offline_retry_queue.dart';

final queue = OfflineRetryQueue(
  store: InMemoryQueueStore(), // swap for your persistent QueueStore
  maxAttempts: 5,
  execute: (item) => api.sendOrder(item.payload),
);
await queue.init(); // restore persisted items on launch

// Safe to call offline, safe to call twice:
await queue.enqueue('order-42', {'total': 99, 'currency': 'QAR'});

// Call when connectivity returns (e.g. from your connectivity listener):
final succeeded = await queue.processDue();
print('replayed: \$succeeded, dead: \${queue.deadLetters.length}');
```

## API

| API | Description |
| --- | --- |
| `OfflineRetryQueue` | `store`, `execute`, `maxAttempts` (5); `init()`, `enqueue(key, payload)`, `processDue()`, `items`, `deadLetters` |
| `QueueStore` | Interface: `load()`, `save(items)` — persist however you like |
| `InMemoryQueueStore` | Ready-made store for tests / session-only queues |
| `QueueItem` | Key, payload, attempts, nextAttemptAt, status; `toJson` / `fromJson` |
| `backoffFor(attempt)` | Capped exponential `Duration` |

## How it works

Items carry an idempotency key, attempt count and next-attempt timestamp. `processDue` only runs due pending items, marks success as done, reschedules failures with capped exponential backoff, and moves exhausted items to dead letters for inspection instead of silently dropping them.

## Example

See [`example/example.dart`](example/example.dart) for a runnable minimal example.

## Contributing

Issues and pull requests are welcome on [GitHub](https://github.com/romaan-khan/offline_retry_queue).

## License

MIT © Romaan Ahmad Khan
