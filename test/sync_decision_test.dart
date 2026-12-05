import 'package:flutter_test/flutter_test.dart';
import 'package:plug_map/data/sync_decision.dart';

void main() {
  test('cloud null keeps local', () {
    expect(
      decideSyncWinner(
        localUpdatedAt: DateTime.utc(2026, 1, 2),
        cloudUpdatedAt: null,
      ),
      SyncWinner.local,
    );
  });

  test('local null uses cloud', () {
    expect(
      decideSyncWinner(
        localUpdatedAt: null,
        cloudUpdatedAt: DateTime.utc(2026, 1, 2),
      ),
      SyncWinner.cloud,
    );
  });

  test('newer cloud wins', () {
    expect(
      decideSyncWinner(
        localUpdatedAt: DateTime.utc(2026, 1, 1),
        cloudUpdatedAt: DateTime.utc(2026, 1, 2),
      ),
      SyncWinner.cloud,
    );
  });

  test('same or newer local wins', () {
    final t = DateTime.utc(2026, 1, 2);
    expect(
      decideSyncWinner(localUpdatedAt: t, cloudUpdatedAt: t),
      SyncWinner.local,
    );
    expect(
      decideSyncWinner(
        localUpdatedAt: DateTime.utc(2026, 1, 3),
        cloudUpdatedAt: t,
      ),
      SyncWinner.local,
    );
  });
}
