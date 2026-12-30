# offline_retry_queue

Offline-first retry queue for Dart and Flutter with idempotency keys, exponential backoff, persistence hooks, and dead-letter handling.

## Install

```yaml
dependencies:
  offline_retry_queue: ^0.1.0
```

## Usage

```dart
final queue = OfflineRetryQueue(store: myStore, execute: (item) => api.send(item.payload));
await queue.enqueue('order-42', {'total': 99}); // safe offline
await queue.processDue(); // call when back online
```

## License

MIT © Romaan Ahmad Khan
