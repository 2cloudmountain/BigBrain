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
}
