import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_flag.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/ui/card_editor/card_editor_view_model.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../courses/courses_view_model_test.dart' show changeUntil;

void main() {
  late AppDatabase db;
  late CardRepository cards;
  late int cardId;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    cards = CardRepository(db);
    final courseId = await CourseRepository(db).addCourse(
      subjectId: await SubjectRepository(db).addSubject('Algèbre'),
      title: 'Groupes',
      content: '',
    );
    await cards.addCards(courseId, const [
      CardDraft(
        type: CardType.memorize,
        context: 'Contexte',
        front: 'Question',
        back: 'Réponse',
      ),
    ]);
    cardId = (await db.select(db.cards).get()).single.id;
  });

  tearDown(() => db.close());

  Future<CardEditorViewModel> load() async {
    final viewModel = CardEditorViewModel(cardId, cards);
    addTearDown(viewModel.dispose);
    await changeUntil(viewModel, () => !viewModel.isLoading);
    return viewModel;
  }

  test('hasChanges is false again when the old text is typed back', () async {
    final viewModel = await load();
    expect(viewModel.hasChanges, isFalse);
    viewModel.front = 'Autre';
    expect(viewModel.hasChanges, isTrue);
    viewModel.front = 'Question';
    expect(viewModel.hasChanges, isFalse);
    viewModel.flag = CardFlag.extra;
    expect(viewModel.hasChanges, isTrue);
  });

  test('save cleans the texts and returns the edited card', () async {
    final viewModel = await load();
    viewModel
      ..front = '    code\n\n'
      ..back = r'$x^2$ '
      ..context = '  '
      ..type = CardType.understand;

    final (:card, :error) = await viewModel.save();

    expect(error, isNull);
    final saved = await cards.getCard(cardId);
    expect(saved.front, '    code');
    expect(saved.back, r'$x^2$');
    expect(saved.context, '');
    expect(saved.type, CardType.understand);
    expect(
      (card!.front, card.back, card.context),
      (saved.front, saved.back, saved.context),
    );
  });

  test('empty sides are refused until they are filled', () async {
    final viewModel = await load();
    viewModel
      ..front = ' \n'
      ..back = '';

    expect(await viewModel.save(), (card: null, error: null));
    expect(viewModel.frontError, 'La question ne peut pas être vide.');
    expect(viewModel.backError, 'La réponse ne peut pas être vide.');
    expect((await cards.getCard(cardId)).front, 'Question');

    viewModel.front = 'Neuf';
    expect(viewModel.frontError, isNull);
    expect(viewModel.backError, isNotNull);
  });

  test('a failed save keeps what was typed', () async {
    final viewModel = await load();
    viewModel.front = 'Neuf';
    await cards.deleteCard(cardId);

    final (:card, :error) = await viewModel.save();

    expect(card, isNull);
    expect(error, 'Impossible d’enregistrer la fiche.');
    expect(viewModel.isSaving, isFalse);
    expect(viewModel.front, 'Neuf');
    expect(viewModel.hasChanges, isTrue);
  });

  test('unknown card: error state', () async {
    cardId = 999;
    final viewModel = await load();
    expect(viewModel.hasError, isTrue);
    expect(viewModel.hasChanges, isFalse);
  });
}
