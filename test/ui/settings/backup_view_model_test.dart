import 'package:big_brain/data/repositories/backup_repository.dart';
import 'package:big_brain/ui/settings/backup_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';

void main() {
  test('the chosen backup is forgotten once imported or given up', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final app = TestApp();
    await app.subjects.addSubject('Algèbre');
    final viewModel = BackupViewModel(
      BackupRepository(app.db, app.backupFiles),
    );
    await viewModel.export(BackupDestination.otherApp);
    app.backupFiles.toChoose = app.backupFiles.shared;

    expect(await viewModel.chooseFile(), isNull);
    expect(viewModel.chosen, isNotNull);
    viewModel.forgetChosen();
    expect(viewModel.chosen, isNull);

    await viewModel.chooseFile();
    expect(await viewModel.restore(), isNull);
    expect(viewModel.chosen, isNull);

    viewModel.dispose();
    await app.db.close();
  });

  test('double tap: a single import; closed meanwhile: no error', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final app = TestApp();
    await app.subjects.addSubject('Algèbre');
    final viewModel = BackupViewModel(
      BackupRepository(app.db, app.backupFiles, lock: app.importLock),
    );
    await viewModel.export(BackupDestination.otherApp);
    app.backupFiles.toChoose = app.backupFiles.shared;

    final choices = [viewModel.chooseFile(), viewModel.chooseFile()];
    expect(viewModel.task, BackupTask.importing);
    expect(await Future.wait(choices), [null, null]);
    expect(viewModel.chosen, isNotNull);

    final restored = viewModel.restore();
    viewModel.dispose();
    expect(await restored, isNull);
    // The lock is free again.
    app.importLock.take(app);
    await app.db.close();
  });

  test('a failed export says if the replaced backup may be lost', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final app = TestApp();
    final viewModel = BackupViewModel(
      BackupRepository(app.db, app.backupFiles),
    );
    app.backupFiles.saveError = StateError('full');
    expect(
      await viewModel.export(BackupDestination.phone),
      'Impossible de créer la sauvegarde. Réessayez.',
    );
    app.backupFiles.saveError = const InterruptedSaveException();
    expect(
      await viewModel.export(BackupDestination.phone),
      allOf(contains('ancienne sauvegarde'), contains('inutilisable')),
    );
    viewModel.dispose();
    await app.db.close();
  });
}
