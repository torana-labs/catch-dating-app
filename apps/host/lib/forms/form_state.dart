import 'package:catch_forms/domain/forms/host_form_analytics.dart';
import 'package:catch_forms/domain/forms/host_form_automation.dart';
import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/forms/host_form_summary.dart';
import 'package:flutter/foundation.dart';

/// Where the form page is: reading the form, or showing it.
enum HostFormStatus { loading, content }

/// Everything the form page shows, as plain values.
@immutable
class HostFormState {
  const HostFormState({
    required this.status,
    this.form,
    this.questionLabels = const <String>[],
    this.analytics,
    this.waiting = const <HostFormInboxEntry>[],
    this.analyticsPending = false,
    this.analyticsFailed = false,
    this.waitingPending = false,
    this.waitingFailed = false,
    this.lettingIn = const <String>{},
    this.busy = false,
    this.letInFailed = false,
    this.versionLine,
    this.latest,
    this.latestFailed = false,
  });

  const HostFormState.loading() : this(status: HostFormStatus.loading);

  final HostFormStatus status;
  final HostFormSummary? form;

  /// Every question's wording, in order.
  final List<String> questionLabels;

  /// Opens, starts and answers of the published version; null before it is
  /// published or while it is read.
  final HostFormAnalytics? analytics;

  /// The published version's counts are still being read, or could not be.
  final bool analyticsPending;
  final bool analyticsFailed;

  /// Answers nobody has reviewed yet, newest first.
  final List<HostFormInboxEntry> waiting;

  /// The waiting answers are still being read.
  final bool waitingPending;

  /// The waiting answers could not be read, so nobody knows who waits.
  final bool waitingFailed;

  /// Applications being let in now.
  final Set<String> lettingIn;

  /// A publish or another form command is running.
  final bool busy;

  /// Letting someone in failed.
  final bool letInFailed;

  /// The published version and what the form is for, as in "Application ·
  /// Version 3"; null before it is published.
  final String? versionLine;

  /// The newest answer to a form nobody reviews; null on an application
  /// form or before any answer.
  final HostFormInboxEntry? latest;

  /// The newest answer could not be read.
  final bool latestFailed;

  bool get isDraft => form?.status == HostFormLifecycleStatus.draft;

  /// What happens when the host lets someone in, in the order the form
  /// runs them.
  List<HostFormAutomationActionKind> get consequences => [
    for (final kind in HostFormAutomationActionKind.values)
      if (form?.consequences.enabledAutomationActionKinds.contains(kind) ??
          false)
        kind,
  ];
}
