import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_forms/data/read_models/host_response_status_counts.dart';
import 'package:catch_forms/domain/forms/host_form_analytics.dart';
import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/host_application_balance.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_forms/parts/host_form_labels.dart';
import 'package:catch_forms/parts/host_form_response_row.dart';
import 'package:catch_host_app/forms/applications_screen.dart';
import 'package:catch_host_app/forms/host_form_operations_controller.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_host_app/forms/responses_body.dart';
import 'package:catch_host_app/forms/responses_filter_sheet.dart';
import 'package:catch_host_app/forms/responses_query_workspace.dart';
import 'package:catch_host_app/forms/responses_state.dart';
import 'package:catch_host_app/forms/sort/application_answer_controller.dart';
import 'package:catch_host_app/forms/sort/application_answer_state.dart';
import 'package:catch_host_app/forms/sort/application_balance_controller.dart';
import 'package:catch_host_app/forms/sort/application_balance_state.dart';
import 'package:catch_host_app/forms/sort/application_sort_body.dart';
import 'package:catch_host_app/forms/sort/application_sort_controller.dart';
import 'package:catch_host_app/forms/sort/application_sort_feedback.dart';
import 'package:catch_host_app/forms/sort/application_sort_state.dart';
import 'package:catch_host_app/forms/sort/widgets/answer_sheet.dart';
import 'package:catch_host_app/forms/sort/widgets/balance_sheet.dart';
import 'package:catch_host_app/forms/sort/widgets/pile_choice_row.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/routing/route_view.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The answers to one form. With no [formId] the address is Applications,
/// everyone waiting across the forms, so it shows [HostApplicationsScreen].
///
/// Reads the answers page by page (with each application's review status),
/// filtered by status (All, a review status, Offered or Withdrawn), sorted
/// newest or oldest first, and narrowed to one published version (the
/// live one by default) and to chosen answers; each status count on an
/// application form comes from the response summaries. Also reads the form
/// itself for its title and count and, on Results, the published version's
/// per-question counts. Opening an answer carries the filtered queue so the
/// answer page can step through it.
///
/// One form's answers are one [CatchViewScreen]: Sort, Responses and Results
/// switch in place, the view named by the link's `section` query
/// ([hostResponsesRouteView]); Edit questions opens the form builder.
class HostResponsesScreen extends ConsumerStatefulWidget {
  const HostResponsesScreen({
    super.key,
    required this.organizerId,
    this.formId,
    this.initialView,
    this.now,
  });

  final String organizerId;
  final String? formId;

  /// The view when the link names none: each question's answers counted on
  /// the results link. Null opens an application form on Sort and any other
  /// on its answers.
  final HostResponsesView? initialView;

  /// A fixed clock for previews and tests; null reads the device clock.
  final DateTime? now;

  @override
  ConsumerState<HostResponsesScreen> createState() =>
      _HostResponsesScreenState();
}

class _HostResponsesScreenState extends ConsumerState<HostResponsesScreen> {
  HostResponsesFilter? _filterChoice;

  /// The view outside a router, as in previews and tests; under one, the
  /// link's `section` is the view.
  HostResponsesView? _localView;

  /// Results was shown once, so its counts keep reading while it waits
  /// offstage.
  bool _resultsShown = false;
  bool _oldestFirst = false;

  /// What the field holds, and the part of it the list was asked for.
  String _search = '';
  String _asked = '';
  Timer? _searchPause;

  HostPileFilter _sortTab = HostPileFilter.toSort;

  /// The applications picked to move together; null while not picking.
  Set<String>? _picked;

  /// Filter by answers is open in place of the list.
  bool _queryOpen = false;

  /// The version listed: unset until the form's live version is known, then
  /// that version, or null for every version.
  String? _versionId;
  bool _versionResolved = false;
  HostFormResponseVersionScope? _scope;
  List<HostFormResponseFilterOption> _options = const [];
  final Map<String, Set<String>> _answers = {};

  /// Bumped on every filter change so an open filter sheet redraws.
  final _revision = ValueNotifier<int>(0);

  @override
  void dispose() {
    _searchPause?.cancel();
    _revision.dispose();
    super.dispose();
  }

  void _change(VoidCallback update) {
    setState(update);
    _revision.value++;
  }

  /// Asks for a name once the typing rests; an empty field asks at once.
  void _searchFor(String value) {
    _searchPause?.cancel();
    setState(() => _search = value);
    if (value.trim().isEmpty) {
      setState(() => _asked = '');
      return;
    }
    _searchPause = Timer(
      CatchMotion.searchDebounce,
      () => setState(() => _asked = value.trim()),
    );
  }

  /// The form whose answers these are; with none, [build] shows Applications.
  String get _formId => widget.formId!;

  HostResponsesView _view(BuildContext context, {required bool sorts}) {
    final view =
        routeViewOf(context, hostResponsesRouteView) ??
        _localView ??
        widget.initialView ??
        HostResponsesView.sort;
    return view == HostResponsesView.sort && !sorts
        ? HostResponsesView.responses
        : view;
  }

  void _select(HostResponsesView view) {
    if (!switchRouteView(context, hostResponsesRouteView, view)) {
      setState(() => _localView = view);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.formId == null) {
      return HostApplicationsScreen(
        organizerId: widget.organizerId,
        now: widget.now,
      );
    }
    final l10n = context.l10n;
    final actor = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final uid = actor.isSettledData ? actor.value : null;
    final formId = _formId;
    final editorRead = catchAsyncStateFromAsyncValue(
      ref.watch(hostFormEditorControllerProvider(widget.organizerId, formId)),
    );
    final editor = editorRead.value;
    final form = editor?.editor.form;
    final reviewed = form?.purpose == HostFormPurpose.application;
    final waitingForForm = form == null;
    final view = _view(context, sorts: reviewed);
    if (view == HostResponsesView.results) _resultsShown = true;
    // An application form opens on what waits for review; any other on all.
    final filter =
        _filterChoice ??
        (reviewed ? HostResponsesFilter.submitted : HostResponsesFilter.all);
    final request = uid == null || waitingForForm
        ? null
        : _request(uid, filter);
    final value = _responses(request);
    _remember(value?.value, request);
    final counts = reviewed
        ? catchAsyncStateFromAsyncValue(
            ref.watch(
              hostResponseStatusCountsProvider(
                organizerId: widget.organizerId,
                formId: formId,
              ),
            ),
          ).value
        : null;
    final page = value?.value;
    final versionId = form?.activeVersionId;
    final results = _resultsShown ? _results(versionId) : null;
    final offers = filter == HostResponsesFilter.offered;
    final state = HostResponsesState(
      status: page == null
          ? HostResponsesStatus.loading
          : HostResponsesStatus.content,
      filter: filter,
      oldestFirst: _oldestFirst,
      search: _search,
      filterCount: switch (filter) {
        HostResponsesFilter.all => _filterCount,
        HostResponsesFilter.offered => 1,
        _ => _filterCount + 1,
      },
      filterSummary: offers ? null : _summary(l10n),
      version: offers ? null : _version,
      counts: {
        // All and Withdrawn are not counted by the response summaries.
        if (counts != null)
          for (final option in HostResponsesFilter.values)
            if (option == HostResponsesFilter.offered)
              option: counts.offered
            else if (counts.review[option.reviewStatus] != null)
              option: counts.review[option.reviewStatus]!,
      },
      entries: [
        for (final entry in page?.inboxEntries ?? const <HostFormInboxEntry>[])
          if (!offers || hostFormEntryIsNamed(entry, _search)) entry,
      ],
      canLoadMore: page?.canLoadMore ?? false,
      loadingMore: page?.loadingMore ?? false,
      loadMoreError: page?.loadMoreError,
      results: results?.value?.questions ?? const [],
      resultsPending:
          _resultsShown &&
          versionId != null &&
          results?.value == null &&
          results?.error == null,
      resultsError: results?.value != null
          ? null
          : results?.error ?? (editor == null ? editorRead.error : null),
    );
    final topBar = CatchTopBar(
      variant: CatchTopBarVariant.tool,
      title: form?.title ?? l10n.hostFormsResponsesTitle,
      kicker: form == null
          ? null
          : l10n.hostFormsResponsesKicker(
              kind: hostFormKindLabel(l10n, form.purpose),
              count: form.submittedResponseCount,
            ),
      back: CatchTopBarBack(label: l10n.hostFormsBack),
      actions: [
        CatchIconAction.toolbar(
          key: const ValueKey<String>('host-responses-edit-questions'),
          icon: CatchIcons.edit,
          tooltip: l10n.hostFormsEditQuestions,
          onPressed: () => context.pushNamed(
            Routes.hostFormBuilderScreen.name,
            pathParameters: {'formId': formId},
            queryParameters: {
              'organizerId': widget.organizerId,
              'view': 'questions',
            },
          ),
        ),
      ],
      action: CatchTopBarAction(
        label: l10n.hostFormsShareTitle,
        onPressed: () => context.pushNamed(
          Routes.hostFormShareScreen.name,
          pathParameters: {'formId': formId},
          queryParameters: {'organizerId': widget.organizerId},
        ),
      ),
    );
    if (actor.isSettledData && uid == null) {
      return CatchRoot(
        child: CatchScreen(
          topBar: topBar,
          body: CatchErrorState(
            title: l10n.hostsHostAuthRequiredScreenTitleSignInRequired,
            message: l10n.hostsHostAuthRequiredScreenMessageSignInToManage,
            retryLabel: l10n.hostsHostAuthRequiredScreenVisiblecopySignIn,
            onRetry: () => hostSwitchTo(context, Routes.authScreen),
          ),
        ),
      );
    }
    final Widget responses;
    // A form's answers wait for the form, so its failure is theirs.
    final formError = waitingForForm ? editorRead.error : null;
    final error = value?.error ?? formError;
    if (error != null && page == null) {
      responses = CatchLocalizedErrorState(
        error,
        title: l10n.hostFormsResponsesLoadFailed,
        context: AppErrorContext.formResponses,
        onRetry: () => request == null
            ? ref.invalidate(
                hostFormEditorControllerProvider(widget.organizerId, formId),
              )
            : ref
                  .read(hostFormResponsesControllerProvider(request).notifier)
                  .retry(),
      );
    } else {
      responses = HostResponsesBody(
        state: state,
        now: widget.now ?? DateTime.now(),
        onSearch: _searchFor,
        onSort: _chooseSort,
        onFilters: () => unawaited(
          _openFilters(
            status: filter,
            counts: state.counts,
            onOpenQuery: versionId == null
                ? null
                : () => setState(() => _queryOpen = true),
          ),
        ),
        onOpen: (entry) => _open(
          entry,
          request,
          state.entries.indexWhere((item) => item.entryId == entry.entryId),
        ),
        onLoadMore: () {
          if (request == null) return;
          unawaited(
            ref
                .read(hostFormResponsesControllerProvider(request).notifier)
                .loadMore(),
          );
        },
      );
    }
    final sortRequest = uid == null || !reviewed ? null : _sortRequest(uid);
    final sort = sortRequest == null
        ? null
        : ref.watch(hostApplicationSortControllerProvider(sortRequest));
    final views = CatchRoot(
      child: CatchViewScreen<HostResponsesView>(
        topBar: topBar,
        label: l10n.hostFormsResponsesViews,
        selected: view,
        onSelected: _select,
        views: [
          if (sortRequest != null && sort != null)
            _sortView(l10n, sortRequest, sort),
          CatchScreenView(
            value: HostResponsesView.responses,
            label: l10n.hostFormsResponsesViewResponses,
            body: responses,
          ),
          CatchScreenView(
            value: HostResponsesView.results,
            label: l10n.hostFormsResponsesViewResults,
            body: HostResponsesResultsBody(
              state: state,
              onRetry: () => ref.invalidate(
                versionId == null
                    ? hostFormEditorControllerProvider(
                        widget.organizerId,
                        formId,
                      )
                    : _analytics(versionId),
              ),
            ),
          ),
        ],
      ),
    );
    // The views keep their place and what they read while the query is over
    // them.
    final query = _queryOpen && versionId != null && uid != null
        ? HostResponsesQueryWorkspace(
            organizerId: widget.organizerId,
            formId: formId,
            formTitle: form?.title,
            versionId: versionId,
            accountId: uid,
            now: widget.now,
            onExit: () => setState(() => _queryOpen = false),
            onOpenResponse: (responseId) => context.pushNamed(
              Routes.hostFormResponseDetailScreen.name,
              pathParameters: {'responseId': responseId},
              queryParameters: {'organizerId': widget.organizerId},
            ),
            onOffer: (query) => context.pushNamed<void>(
              Routes.hostResponseQueryOfferScreen.name,
              pathParameters: {'formId': formId},
              queryParameters: {'organizerId': widget.organizerId},
              extra: query,
            ),
          )
        : null;
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: query != null,
          child: ExcludeFocus(excluding: query != null, child: views),
        ),
        ?query,
      ],
    );
  }

  CatchScreenView<HostResponsesView> _sortView(
    AppLocalizations l10n,
    HostFormResponseListRequest request,
    HostApplicationSortState sort,
  ) {
    final shown = {
      for (final entry in sort.inTab(_sortTab))
        entry.application!.applicationId,
    };
    final picked = _picked?.intersection(shown);
    final sorter = ref.read(
      hostApplicationSortControllerProvider(request).notifier,
    );
    final counting = catchAsyncStateFromAsyncValue(ref.watch(_balance));
    final count = counting.value;
    // Who waits decides who is counted, unless a filter hides some of them.
    if (_filterCount == 0) {
      ref.listen(hostApplicationSortControllerProvider(request), (_, sort) {
        if (sort.loading) return;
        ref.read(_balance.notifier).follow({
          for (final entry in sort.entries) entry.application!.applicationId,
        });
      });
    }
    final answer = ref.watch(_answer);
    final letIn = sort.count(HostPileFilter.letIn);
    final notNow = sort.count(HostPileFilter.notNow);
    return CatchScreenView(
      value: HostResponsesView.sort,
      label: l10n.hostSortView,
      dock: picked == null
          ? !answer.started && letIn + notNow == 0
                ? null
                : CatchDock(
                    header: CatchText(
                      answer.sending
                          ? l10n.hostAnswerProgress(
                              count: answer.outcomes.length,
                              total: answer.people.length,
                            )
                          : l10n.hostAnswerReady(letIn: letIn, notNow: notNow),
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                    ),
                    primary: CatchDockAction(
                      key: const ValueKey<String>('host-sort-review'),
                      label: l10n.hostAnswerTitle,
                      onPressed: () => unawaited(_review(request)),
                    ),
                  )
          : CatchDock.custom(
              header: CatchText(
                picked.isEmpty
                    ? l10n.hostSortPickPrompt
                    : l10n.hostSortMovePicked(count: picked.length),
                tone: CatchTextTone.secondary,
              ),
              child: HostPileChoiceRow(
                pile: _sortTab.pile,
                onMove: picked.isEmpty
                    ? null
                    : (pile) {
                        setState(() => _picked = null);
                        unawaited(
                          _move(request, {for (final id in picked) id: pile}),
                        );
                      },
              ),
            ),
      body: HostApplicationSortBody(
        state: sort,
        tab: _sortTab,
        now: widget.now ?? DateTime.now(),
        onTab: (tab) => setState(() {
          _sortTab = tab;
          _picked = null;
        }),
        onOpen: (entry) => _open(
          entry,
          request,
          sort.inTab(_sortTab).indexOf(entry),
          sortTab: _sortTab,
        ),
        onMove: (entry, pile) => unawaited(
          _move(request, {
            entry.application!.applicationId: pile,
          }, name: hostFormEntryName(entry)),
        ),
        picked: picked,
        onPicking: () =>
            setState(() => _picked = _picked == null ? const {} : null),
        onPick: (id) => setState(
          () => _picked = picked!.contains(id)
              ? picked.difference({id})
              : {...picked, id},
        ),
        onPickAll: () => setState(() => _picked = shown),
        onFilters: _scope?.activeVersionId != null || _options.isNotEmpty
            ? () => unawaited(_openFilters())
            : null,
        filterCount: _filterCount,
        filterSummary: _summary(l10n),
        tally: count == null ? null : HostApplicationTally.of(count, sort),
        onBalance: count == null || count.questions.isEmpty
            ? null
            : () => unawaited(_chooseBalance(count)),
        onRetryTally: count == null && counting.error != null
            ? () => ref.read(_balance.notifier).retry()
            : null,
        onLoadMore: sorter.loadMore,
        onRetry: sorter.retry,
      ),
    );
  }

  HostApplicationBalanceControllerProvider get _balance =>
      hostApplicationBalanceControllerProvider(
        organizerId: widget.organizerId,
        formId: _formId,
      );

  HostApplicationAnswerControllerProvider get _answer =>
      hostApplicationAnswerControllerProvider(
        organizerId: widget.organizerId,
        formId: _formId,
      );

  /// Reviews what goes out, sends it and shows how it went. Who is listed is
  /// settled when it opens, so a teammate's move never adds someone unseen.
  Future<void> _review(HostFormResponseListRequest request) async {
    final sort = ref.read(hostApplicationSortControllerProvider(request));
    final count = catchAsyncStateFromAsyncValue(ref.read(_balance)).value;
    final people = <String, HostAnswerPerson>{
      for (final pile in const [HostPileFilter.letIn, HostPileFilter.notNow])
        for (final entry in sort.inTab(pile))
          entry.application!.applicationId: (
            name: hostFormEntryName(entry) ?? context.l10n.hostFormsAnonymous,
            pile: pile.pile!,
          ),
    };
    await showCatchBottomSheet<void>(
      context: context,
      builder: (sheetContext) => Consumer(
        builder: (_, ref, _) => HostAnswerSheet(
          people: people,
          toSort: sort.count(HostPileFilter.toSort),
          maybe: sort.count(HostPileFilter.maybe),
          tally: count == null
              ? null
              : HostApplicationTally.of(count, sort).once(),
          answer: ref.watch(_answer),
          onSend: (people) =>
              unawaited(ref.read(_answer.notifier).send(people)),
          onDone: () => Navigator.of(sheetContext).pop(),
        ),
      ),
    );
    if (mounted) ref.read(_answer.notifier).clear();
  }

  /// Picks the question the team counts people by.
  Future<void> _chooseBalance(HostApplicationBalanceRead count) =>
      showCatchBottomSheet<void>(
        context: context,
        builder: (_) => HostBalanceSheet(
          questions: count.questions,
          balance: count.balance,
          onSave: ref.read(_balance.notifier).choose,
        ),
      );

  /// Moves people between piles and offers to put them back.
  Future<void> _move(
    HostFormResponseListRequest request,
    Map<String, HostApplicationPile?> piles, {
    String? name,
  }) =>
      moveHostApplications(context, request: request, piles: piles, name: name);

  CatchAsyncState<HostFormResponsesState>? _responses(
    HostFormResponseListRequest? request,
  ) => request == null
      ? null
      : catchAsyncStateFromAsyncValue(
          ref.watch(hostFormResponsesControllerProvider(request)),
        );

  HostFormAnalyticsProvider _analytics(String versionId) =>
      hostFormAnalyticsProvider(
        organizerId: widget.organizerId,
        formId: _formId,
        versionId: versionId,
      );

  CatchAsyncState<HostFormAnalytics>? _results(String? versionId) =>
      versionId == null
      ? null
      : catchAsyncStateFromAsyncValue(ref.watch(_analytics(versionId)));

  /// The people with an offer are read as one short list, which no version,
  /// answer or name narrows; [hostFormEntryIsNamed] looks for the name here.
  HostFormResponseListRequest _request(String uid, HostResponsesFilter filter) {
    final offers = filter == HostResponsesFilter.offered;
    return HostFormResponseListRequest(
      organizerId: widget.organizerId,
      accountUid: uid,
      formId: _formId,
      includeApplications: true,
      reviewStatus: filter.reviewStatus,
      offeredOnly: offers,
      versionId: offers ? null : _versionId,
      answerFilters: offers ? const {} : Map.unmodifiable(_answers),
      query: offers || _asked.isEmpty ? null : _asked,
      oldestFirst: _oldestFirst,
    );
  }

  /// Sort holds everyone waiting, whichever version they answered, until the
  /// host narrows it.
  HostFormResponseListRequest _sortRequest(String uid) =>
      HostFormResponseListRequest(
        organizerId: widget.organizerId,
        accountUid: uid,
        formId: _formId,
        includeApplications: true,
        versionId: _filterCount == 0 ? null : _versionId,
        answerFilters: Map.unmodifiable(_answers),
        oldestFirst: _oldestFirst,
      );

  /// Keeps the version scope and answer filter options the last page
  /// reported, and lists the live version once it is first known.
  void _remember(
    HostFormResponsesState? page,
    HostFormResponseListRequest? request,
  ) {
    if (page == null || request == null) return;
    if (page.versionScope case final scope?) _scope = scope;
    _options = page.answerFilterOptions;
    final live = _scope?.activeVersionId;
    if (!_versionResolved && live != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _versionResolved) return;
        _change(() {
          _versionId = live;
          _versionResolved = true;
        });
      });
    }
  }

  /// A version id's number, as in form_v3 for version 3.
  static int _versionNumber(String id) =>
      int.tryParse(id.split('_v').last) ?? 0;

  HostResponsesVersion? get _version {
    final scope = _scope;
    if (scope?.activeVersionId == null) return null;
    return HostResponsesVersion(
      published: scope!.publishedVersion,
      selected: _versionId == null ? null : _versionNumber(_versionId!),
    );
  }

  /// A version other than the live one counts as a filter, as do answers.
  int get _filterCount =>
      _answers.length +
      (_versionResolved && _versionId != _scope?.activeVersionId ? 1 : 0);

  String? _summary(AppLocalizations l10n) {
    final parts = [
      if (_versionResolved && _versionId != _scope?.activeVersionId)
        _versionId == null
            ? l10n.hostFormsResponsesAllVersions
            : l10n.hostFormsResponsesVersion(
                version: _versionNumber(_versionId!),
              ),
      ...hostResponsesAnswerWords(_options, _answers),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  void _clearFilters() => _change(() {
    _answers.clear();
    _versionId = _scope?.activeVersionId;
    _versionResolved = true;
  });

  Future<void> _chooseSort() async {
    final l10n = context.l10n;
    final oldest = await showCatchSelectionSheet<bool>(
      context: context,
      title: l10n.hostCustomersSort,
      value: _oldestFirst,
      items: [
        CatchSelectionMenuItem(
          value: false,
          label: l10n.hostApplicationsSortNewest,
        ),
        CatchSelectionMenuItem(
          value: true,
          label: l10n.hostApplicationsSortOldest,
        ),
      ],
    );
    if (oldest != null && mounted) _change(() => _oldestFirst = oldest);
  }

  /// Sort lists its piles, so it opens them without a [status].
  Future<void> _openFilters({
    HostResponsesFilter? status,
    Map<HostResponsesFilter, int> counts = const {},
    VoidCallback? onOpenQuery,
  }) => showCatchBottomSheet<void>(
    context: context,
    builder: (sheetContext) => ValueListenableBuilder<int>(
      valueListenable: _revision,
      builder: (context, _, _) => HostResponsesFilterSheet(
        status: status == null ? null : _filterChoice ?? status,
        counts: counts,
        onStatus: (status) => _change(() => _filterChoice = status),
        onOpenQuery: onOpenQuery == null
            ? null
            : () {
                Navigator.of(sheetContext).pop();
                onOpenQuery();
              },
        version: _version,
        options: _options,
        answers: Map.unmodifiable(_answers),
        onVersion: (number) => _change(() {
          _versionId = number == null ? null : '${widget.formId}_v$number';
          _versionResolved = true;
          // Another version asks other questions; its options load anew.
          _answers.clear();
          _options = const [];
        }),
        onAnswers: (questionId, values) => _change(() {
          if (values.isEmpty) {
            _answers.remove(questionId);
          } else {
            _answers[questionId] = Set.unmodifiable(values);
          }
        }),
        onReset:
            _filterCount == 0 &&
                (status == null ||
                    (_filterChoice ?? status) == HostResponsesFilter.all)
            ? null
            : () {
                _clearFilters();
                if (status != null) {
                  _change(() => _filterChoice = HostResponsesFilter.all);
                }
              },
      ),
    ),
  );

  void _open(
    HostFormInboxEntry entry,
    HostFormResponseListRequest? request,
    int index, {
    HostPileFilter? sortTab,
  }) {
    final queue = request == null
        ? null
        : HostResponsesQueue(
            request: request,
            entryId: entry.entryId,
            index: index,
            sortTab: sortTab,
          );
    if (entry.application case final application?) {
      context.pushNamed(
        Routes.hostApplicationDetailScreen.name,
        pathParameters: {'applicationId': application.applicationId},
        queryParameters: {'organizerId': widget.organizerId},
        extra: queue,
      );
    } else if (entry.response case final response?) {
      context.pushNamed(
        Routes.hostFormResponseDetailScreen.name,
        pathParameters: {'responseId': response.responseId},
        queryParameters: {'organizerId': widget.organizerId},
        extra: queue,
      );
    }
  }
}

/// Where a form's answers keep their view: `section`, since they can sit
/// beside People, whose views own `view`. Every switch writes it, because
/// the route picks the opening view.
const hostResponsesRouteView = RouteView<HostResponsesView>(
  key: 'section',
  values: HostResponsesView.values,
);
