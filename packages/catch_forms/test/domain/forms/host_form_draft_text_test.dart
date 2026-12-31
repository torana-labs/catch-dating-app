import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_forms/domain/forms/host_form_question.dart';
import 'package:catch_forms/domain/forms/host_form_section.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a draft reads back text the host has cleared', () {
    final question = HostFormQuestion.create(
      questionId: 'pace',
      kind: HostFormQuestionKind.singleChoice,
    );
    final cleared = question
        .replaceOption(0, question.options.first.copyWith(label: ''))
        .copyWith(label: '');
    expect(cleared.label, isEmpty);
    expect(cleared.options.first.label, isEmpty);

    final section = HostFormSection.create(sectionId: 'about');
    expect(section.copyWith(title: '').title, isEmpty);

    final definition = HostFormDefinition.fromMap(const {}).copyWith(
      title: '',
      completionTitle: '',
      consentCopy: '',
      consentVersion: '',
      retentionCopy: '',
    );
    expect([
      definition.title,
      definition.completionTitle,
      definition.consentCopy,
      definition.consentVersion,
      definition.retentionCopy,
    ], everyElement(isEmpty));
  });

  test('text that is missing, and an empty id, are still refused', () {
    final question = HostFormQuestion.fromMap(const {'questionId': ''});
    expect(() => question.label, throwsFormatException);
    expect(() => question.questionId, throwsFormatException);
    expect(
      () => HostFormDefinition.fromMap(const {}).title,
      throwsFormatException,
    );
  });
}
