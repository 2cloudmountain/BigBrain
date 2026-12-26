import 'package:drift/drift.dart';

import '../../domain/scheduling/review_day.dart';
import '../services/database/app_database.dart';

/// The settings of the app, except those of the AI (see AiRepository).
class SettingsRepository {
  const SettingsRepository(this._db);

  final AppDatabase _db;

  /// The table has a single row, or none while nothing was changed.
  static const _rowId = 1;

  SimpleSelectStatement<$SettingsTable, SettingsRow> get _row =>
      _db.select(_db.settings)..where((s) => s.id.equals(_rowId));

  Future<int> getNewCardsPerDay() async =>
      _newCardsPerDay(await _row.getSingleOrNull());

  /// Emits the current value, then again after each change.
  Stream<int> watchNewCardsPerDay() =>
      _row.watchSingleOrNull().map(_newCardsPerDay).distinct();

  Future<void> setNewCardsPerDay(int value) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(
        SettingsCompanion.insert(
          id: const Value(_rowId),
          newCardsPerDay: value,
        ),
      );

  static int _newCardsPerDay(SettingsRow? row) =>
      row?.newCardsPerDay ?? defaultNewCardsPerDay;
}
