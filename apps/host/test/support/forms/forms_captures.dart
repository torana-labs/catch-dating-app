import 'package:catch_forms/domain/forms/host_event_offer.dart';
import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_editor.dart';
import 'package:catch_forms/domain/forms/host_form_question.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/forms/host_offer_payment_request.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_host_app/forms/applications_body.dart';
import 'package:catch_host_app/forms/applications_state.dart';
import 'package:catch_host_app/forms/form_detail_body.dart';
import 'package:catch_host_app/forms/form_new_body.dart';
import 'package:catch_host_app/forms/form_new_state.dart';
import 'package:catch_host_app/forms/form_questions_body.dart';
import 'package:catch_host_app/forms/form_questions_state.dart';
import 'package:catch_host_app/forms/form_share_body.dart';
import 'package:catch_host_app/forms/form_state.dart';
import 'package:catch_host_app/forms/forms_body.dart';
import 'package:catch_host_app/forms/forms_state.dart';
import 'package:catch_host_app/forms/offer_body.dart';
import 'package:catch_host_app/forms/offer_screen.dart';
import 'package:catch_host_app/forms/offer_state.dart';
import 'package:catch_host_app/forms/response_body.dart';
import 'package:catch_host_app/forms/response_state.dart';
import 'package:catch_host_app/forms/responses_body.dart';
import 'package:catch_host_app/forms/responses_state.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

import 'forms_fixtures.dart';

/// The forms capture fixtures: each screen body in its screen chrome with
/// the board copy as fixture state (Lantern Lane, the Sunday run).

Widget _frame({
  required CatchTopBar Function(AppLocalizations l10n) topBar,
  required Widget body,
  CatchDock Function(AppLocalizations l10n)? dock,
  Widget? titleCard,
}) => CatchRoot(
  child: Builder(
    builder: (context) => CatchScreen(
      topBar: topBar(context.l10n),
      titleCard: titleCard,
      body: body,
      dock: dock?.call(context.l10n),
    ),
  ),
);

/// People › Forms as the People screen draws it: one header, the People,
/// Messages and Forms switcher, and the Forms view.
Widget hostFormsCapture() => CatchRoot(
  child: Builder(
    builder: (context) {
      final l10n = context.l10n;
      return CatchViewScreen<String>(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tabHome,
          title: l10n.hostPeopleTitle,
        ),
        label: l10n.hostPeopleViewsLabel,
        selected: 'forms',
        onSelected: (_) {},
        views: [
          CatchScreenView(
            value: 'people',
            label: l10n.hostPeopleViewPeople,
            body: const SizedBox.shrink(),
          ),
          CatchScreenView(
            value: 'messages',
            label: l10n.hostPeopleViewMessages,
            body: const SizedBox.shrink(),
          ),
          CatchScreenView(
            value: 'forms',
            label: l10n.hostPeopleViewForms,
            button: CatchTopBarAction(
              label: l10n.hostFormsNewForm,
              onPressed: () {},
            ),
            body: HostFormsBody(
              state: HostFormsState(
                status: HostFormsStatus.content,
                forms: formsList,
                newResponseCounts: const {
                  'join-the-run': 12,
                  'quiz-enquiries': 2,
                  'supper-waitlist': 9,
                  'summer-league': 0,
                },
              ),
              onOpenForm: (_) {},
              onCreate: () {},
              onLoadMore: () {},
              onSearch: (_) {},
              onFilters: () {},
            ),
          ),
        ],
      );
    },
  ),
);

final _formState = HostFormState(
  form: formSummary(),
  questionLabels: const [
    'Your easy pace',
    'How far do you usually go?',
    'How did you hear about us?',
    'Phone',
  ],
  analytics: formAnalytics,
  waiting: formEntries,
);

Widget hostFormCapture() => _frame(
  topBar: (l10n) => CatchTopBar(
    variant: CatchTopBarVariant.tool,
    title: 'Join the Sunday run',
    kicker: l10n.hostFormsFormKicker(placement: l10n.hostFormsPlacementPage),
    back: CatchTopBarBack(label: l10n.hostFormsBack, onPressed: () {}),
    action: CatchTopBarAction(label: l10n.hostFormsSettings, onPressed: () {}),
  ),
  titleCard: HostFormTitleCard(
    state: _formState,
    onShare: () {},
    onEditQuestions: () {},
    onPublish: () {},
  ),
  body: HostFormDetailBody(
    data: CatchData.ready(_formState),
    now: formsNow,
    onOpenResponse: (_) {},
    onLetIn: (_) {},
    onSeeAll: () {},
    onChangeConsequences: () {},
  ),
);

Widget hostFormBuilderCapture() => _frame(
  topBar: (l10n) => CatchTopBar(
    variant: CatchTopBarVariant.tool,
    title: l10n.hostFormsQuestionsTitle,
    kicker: 'Join the Sunday run',
    back: CatchTopBarBack(label: l10n.hostFormsBack, onPressed: () {}),
    action: CatchTopBarAction(label: l10n.hostFormsPreview, onPressed: () {}),
  ),
  body: HostFormQuestionsBody(
    data: CatchData.ready(
      HostFormQuestionsState(
        sections: const [
          HostFormQuestionsSection(sectionId: 'about', title: 'About you'),
        ],
        questions: [
          for (final (index, question) in [
            formQuestion(
              'name',
              'What should we call you on the night?',
              required: true,
            ),
            formQuestion(
              'food',
              'Any food we should know about?',
              kind: HostFormQuestionKind.multiChoice,
              required: true,
              choices: const [
                'None',
                'Vegetarian',
                'Jain',
                'Vegan',
                'An allergy (tell us)',
              ],
            ),
            formQuestion(
              'before',
              'Been to a quiz night before?',
              kind: HostFormQuestionKind.boolean,
            ),
            formQuestion(
              'heard',
              'How did you hear about us?',
              kind: HostFormQuestionKind.singleChoice,
              choices: const ['Instagram', 'A friend', 'Catch', 'Walked past'],
            ),
          ].indexed)
            HostFormQuestionSlot(
              sectionIndex: 0,
              questionIndex: index,
              question: question,
            ),
        ],
      ),
    ),
    onOpen: (_) {},
    onAdd: (_) {},
    onEditSection: (_) {},
    onAddSection: () {},
    onReload: () {},
  ),
  dock: (l10n) => CatchDock(
    primary: CatchDockAction(
      label: l10n.hostFormsQuestionsSave,
      onPressed: () {},
    ),
    secondary: CatchDockAction(
      label: l10n.hostFormsQuestionsDiscard,
      onPressed: () {},
    ),
  ),
);

/// Everyone waiting for a decision, as Today's one row opens it.
Widget hostApplicationsCapture() => _frame(
  topBar: (l10n) => CatchTopBar(
    variant: CatchTopBarVariant.tool,
    title: l10n.hostApplicationsTitle,
    kicker: l10n.hostApplicationsWaiting(count: formEntries.length),
    back: CatchTopBarBack(label: l10n.hostFormsBack, onPressed: () {}),
  ),
  body: HostApplicationsBody(
    data: CatchData.ready(HostApplicationsState.of(formEntries)),
    now: formsNow,
    onOpen: (_) {},
    onLoadMore: () {},
  ),
);

/// One form's answers as the screen draws them: one header with Edit
/// questions and Share, the Responses and Results switcher, and Responses.
///
/// The default is the Sunday run; a marketing capture passes its own form's
/// [title], how many answered and who is waiting.
Widget hostResponsesCapture({
  String title = 'Join the Sunday run',
  int count = 61,
  List<HostFormInboxEntry>? entries,
}) => CatchRoot(
  child: Builder(
    builder: (context) {
      final l10n = context.l10n;
      return CatchViewScreen<HostResponsesView>(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: title,
          kicker: l10n.hostFormsResponsesKicker(
            kind: l10n.hostFormsKindApplication,
            count: count,
          ),
          back: CatchTopBarBack(label: l10n.hostFormsBack, onPressed: () {}),
          actions: [
            CatchIconAction(
              tooltip: l10n.hostFormsEditQuestions,
              size: GeneratedCatchSizeTokens.controlMd,
              onPressed: () {},
              child: CatchIcon(CatchIcons.edit),
            ),
          ],
          action: CatchTopBarAction(
            label: l10n.hostFormsShareTitle,
            onPressed: () {},
          ),
        ),
        label: l10n.hostFormsResponsesViews,
        selected: HostResponsesView.responses,
        onSelected: (_) {},
        views: [
          CatchScreenView(
            value: HostResponsesView.responses,
            label: l10n.hostFormsResponsesViewResponses,
            body: HostResponsesBody(
              state: HostResponsesState(
                status: HostResponsesStatus.content,
                filter: entries == null
                    ? HostResponsesFilter.all
                    : HostResponsesFilter.submitted,
                entries: entries ?? formReviewedEntries,
              ),
              now: formsNow,
              onSearch: (_) {},
              onSort: () {},
              onFilters: () {},
              onOpen: (_) {},
              onLoadMore: () {},
            ),
          ),
          CatchScreenView(
            value: HostResponsesView.results,
            label: l10n.hostFormsResponsesViewResults,
            body: HostResponsesResultsBody(
              onRetry: () {},
              state: const HostResponsesState(
                status: HostResponsesStatus.content,
              ),
            ),
          ),
        ],
      );
    },
  ),
);

/// One person's answers to one form: who, which form, where they came from
/// and what they said.
typedef HostResponseStory = ({
  String name,
  String form,
  List<String> facts,
  List<HostResponseAnswer> answers,
});

const HostResponseStory hostRunResponseStory = (
  name: 'Tara Menon',
  form: 'Join the Sunday run',
  facts: ['Instagram bio', '+91 90000 00015'],
  answers: [
    HostResponseAnswer(
      question: 'Your easy pace',
      answer: 'Steady, 6:00 to 7:00 a km',
    ),
    HostResponseAnswer(question: 'How far do you usually go?', answer: '5 km'),
    HostResponseAnswer(
      question: 'Anything we should know?',
      answer:
          'Coming back from a knee injury, so I would like the 5 km loop '
          'for now.',
    ),
    HostResponseAnswer(
      question: 'How did you hear about us?',
      answer: 'Instagram',
    ),
  ],
);

Widget hostResponseCapture([HostResponseStory story = hostRunResponseStory]) =>
    _frame(
      topBar: (l10n) => CatchTopBar(
        variant: CatchTopBarVariant.tool,
        title: story.name,
        kicker: l10n.hostFormsResponseKicker(
          form: story.form,
          ago: '2 days ago',
        ),
        back: CatchTopBarBack(label: l10n.hostFormsBack, onPressed: () {}),
        action: CatchTopBarAction(
          label: l10n.hostFormsResponseMessage,
          onPressed: () {},
        ),
      ),
      body: HostResponseBody(
        data: CatchData.ready(
          HostResponseState(
            name: story.name,
            review: HostApplicationReviewStatus.submitted,
            facts: story.facts,
            answers: story.answers,
            showNote: true,
            primary: HostResponsePrimary.offer,
            canDecline: true,
            canMessage: true,
          ),
        ),
        note: '',
        onNote: (_) {},
        onOpenFile: (_) {},
      ),
      dock: (l10n) => CatchDock(
        primary: CatchDockAction(
          label: l10n.hostFormsResponseOffer,
          onPressed: () {},
        ),
        secondary: CatchDockAction(
          label: l10n.hostFormsReviewNotNow,
          onPressed: () {},
        ),
      ),
    );

/// An offer with its payment request. With [requestFailed] the request could
/// not be sent, which its section says.
Widget hostOfferCapture({bool requestFailed = false}) {
  final events = [
    HostOfferEvent(
      id: 'n8',
      name: 'Salt Air Social Run',
      startsAt: DateTime(2026, 11, 15, 6, 30),
    ),
    HostOfferEvent(
      id: 'n15',
      name: 'Salt Air Social Run',
      startsAt: DateTime(2026, 11, 22, 6, 30),
    ),
    HostOfferEvent(
      id: 'n22',
      name: 'Half-marathon training: 15K',
      startsAt: DateTime(2026, 11, 29, 6),
    ),
  ];
  return _frame(
    topBar: (l10n) => hostOfferTopBar(l10n, 'Tara Menon'),
    body: HostOfferBody(
      state: HostOfferState(
        stage: HostOfferStage.selected,
        events: events,
        event: events.first,
        selected: HostOfferSelected(
          name: 'Tara',
          status: HostOfferStatus.offered,
          expiresAt: DateTime(2026, 11, 13, 21),
          message:
              'Hi Tara! There’s a place for you on the Sunday 15 Nov run. '
              'The offer is open until Friday at 9 PM. Book here: ${Brand.webDomain}/o/4fk2',
          canOpenWhatsapp: true,
          paymentRequest: HostOfferRequestView(
            failed: requestFailed,
            request: const HostOfferPaymentRequest(
              lanes: {
                HostPaymentRequestLane.email: HostPaymentRequestStatus.ready,
                HostPaymentRequestLane.whatsapp: HostPaymentRequestStatus.ready,
              },
              message:
                  'Hi Tara,\n\nLantern Lane is offering you a spot at Sunday '
                  'run on Sun, November 15, 6:30 AM.\n\nAmount: ₹499\n'
                  'Pay by: Fri, November 13, 9:00 PM',
            ),
          ),
        ),
      ),
      bankChecked: false,
      reference: '',
      manualNote: '',
      onChoose: (_) {},
      onLoadMoreEvents: () {},
      onAddToPeople: (_) {},
      onOpenSettings: () {},
      onPersonalLink: (_, _) {},
      onOpenExisting: (_) {},
      onPrepareMessage: () {},
      onOpenWhatsapp: () {},
      onCopyMessage: () {},
      onSendRequest: () {},
      onReference: (_) {},
      onManualNote: (_) {},
      onBankChecked: (_) {},
      onAdmit: () {},
      onRetry: () {},
    ),
    dock: (l10n) => CatchDock(
      primary: CatchDockAction(
        label: l10n.hostFormsOfferDone,
        onPressed: () {},
      ),
    ),
  );
}

Widget hostFormNewCapture() {
  HostFormTemplateSummary template(String id, HostFormPurpose purpose) =>
      HostFormTemplateSummary(
        templateId: id,
        version: 1,
        title: id,
        description: null,
        purpose: purpose,
        identityPolicy: HostFormIdentityPolicy.phoneVerified,
        sectionCount: 1,
        questionCount: 3,
      );
  final choices = HostFormNewState.kinds([
    template('application', HostFormPurpose.application),
    template('interest', HostFormPurpose.registration),
    template('enquiry', HostFormPurpose.intake),
    template('feedback', HostFormPurpose.feedback),
  ]);
  return _frame(
    topBar: (l10n) => CatchTopBar(
      variant: CatchTopBarVariant.tool,
      title: l10n.hostFormsNewTitle,
      back: CatchTopBarBack(
        label: l10n.hostFormsClose,
        close: true,
        onPressed: () {},
      ),
    ),
    body: HostFormNewBody(
      state: HostFormNewState(choices: choices),
      onChoose: (_) {},
      onTemplates: () {},
    ),
  );
}

Widget hostFormShareCapture() => _frame(
  topBar: (l10n) => CatchTopBar(
    variant: CatchTopBarVariant.tool,
    title: l10n.hostFormsShareTitle,
    kicker: 'Join the Sunday run',
    back: CatchTopBarBack(label: l10n.hostFormsBack, onPressed: () {}),
  ),
  body: HostFormShareBody(
    data: const CatchData.ready('${Brand.webOrigin}/lanternlane/join-the-run/'),
    onShare: (_) {},
  ),
);

/// The captures by id, as the catalog and the capture test name them.
final hostFormsCaptures = <String, Widget Function()>{
  'host_forms_phone': hostFormsCapture,
  'host_form_phone': hostFormCapture,
  'host_form_new_phone': hostFormNewCapture,
  'host_form_share_phone': hostFormShareCapture,
  'host_form_builder_phone': hostFormBuilderCapture,
  'host_applications_phone': hostApplicationsCapture,
  'host_responses_phone': () => hostResponsesCapture(),
  'host_response_phone': () => hostResponseCapture(),
  'host_offer_phone': hostOfferCapture,
};
