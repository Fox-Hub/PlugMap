/// ローカルとクラウドの [updatedAt] から採用側を決める（last-write-wins）。
enum SyncWinner { local, cloud }

SyncWinner decideSyncWinner({
  required DateTime? localUpdatedAt,
  required DateTime? cloudUpdatedAt,
}) {
  if (cloudUpdatedAt == null) return SyncWinner.local;
  if (localUpdatedAt == null) return SyncWinner.cloud;
  // 同時刻はローカル優先（直近の端末操作を落とさない）
  if (!localUpdatedAt.toUtc().isBefore(cloudUpdatedAt.toUtc())) {
    return SyncWinner.local;
  }
  return SyncWinner.cloud;
}
