import 'dart:async';

import 'package:catch_platform/riverpod_ui/pending_write_observer.dart';
import 'package:catch_test_support/practice_backend/practice_backend.dart';
import 'package:catch_test_support/section_edges.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// What went wrong, and what the person was doing.
typedef ScreenProblem = ({String doing, String what});

/// Text no screen should show a person.
final _oddText = RegExp(
  r"\bnull\b|\bNaN\b|Instance of '|Exception\b|\bundefined\b",
);

/// What a person can take to mean that something did not load.
final _saysFailed = RegExp(
  r'did(?:n.t| not) load|could(?:n.t| not)|can.t (?:be|load|reach)|unable to|'
  'unavailable|something went wrong|connection issue|try again|having trouble',
  caseSensitive: false,
);

/// A line that says what was pressed did not work. A second try that fails the
/// same way leaves it as it is.
final _saysRefused = RegExp(
  '${_saysFailed.pattern}|(?:was|were)n.t (?:saved|sent)|can.t find',
  caseSensitive: false,
);

/// A line that says there is nothing, which a failed load cannot know.
final _claimsNothing = RegExp(
  r'^(?:no |none\b|nothing\b|nobody\b|not (?:set|saved|connected)|0$)',
  caseSensitive: false,
);

/// Lines that only look like such a claim, with what they are.
const _notClaims = {
  // Describes the free way to make an offer.
  'No payment — guests just accept the offer.',
};

/// The one label that shows when the backend answered: `hostProgramShareUpdated`
/// on a program's counts page. The backend's clock is real and runs in its own
/// process, so a minute can pass between two looks. A missing or odd time does
/// not match, and still counts as a change.
final _countedAt = RegExp(r'^Counted at \d{1,2}:\d{2}(?:\s[AP]M)?\.');

/// The time on a live event's screens (`hostLiveTag`), which is the phone's
/// own clock and moves on by itself.
final _liveAt = RegExp(r'^Live · (\d{1,2}:\d{2}(?:\s[AP]M)?)$');

/// [lines] without the clocks that move while the sweep looks: when the
/// backend counted, and the time now where a live screen says it.
Set<String> _withoutClocks(Set<String> lines) {
  final now = {for (final line in lines) ?_liveAt.firstMatch(line)?.group(1)};
  return {
    for (final line in lines)
      if (_liveAt.hasMatch(line))
        'Live · now'
      else if (now.contains(line))
        'now'
      else
        line.replaceFirst(_countedAt, 'Counted.'),
  };
}

final _fromRequest = RegExp(
  r'error=(?:\[(?:cloud_firestore|firebase_functions)/'
  // Reads left open when someone signs out.
  '|You need to be signed in)',
);

/// Refusals the app expects and says something sensible about.
const _expected = {
  // Whether this person has a place in the event's chat.
  'getEventChatAccess': 'permission-denied',
  // Whether a guest list is waiting for review.
  'importGuestList': 'not-found: No guest list is waiting for review.',
  // The practice event is still to come, and feedback opens once it ends.
  'write eventSuccessFeedback': 'permission-denied',
};

/// Uses one screen the way a person does, and notes what goes wrong.
class ScreenSweep {
  ScreenSweep(this.tester, this.backend, {this.mayBeRefused = false});

  final WidgetTester tester;
  final PracticeBackend backend;

  /// Whether the screen shows something that belongs to someone else.
  final bool mayBeRefused;
  final problems = <ScreenProblem>[];

  /// Failures the app wrote to its log, a line each.
  final logged = <String>[];
  String doing = 'opening it';

  void note(String what) {
    final problem = (doing: doing, what: what);
    if (!problems.contains(problem)) problems.add(problem);
  }

  /// Opens a screen with [pump] and judges what it shows.
  Future<void> open(Future<void> Function() pump) async {
    doing = 'opening it';
    await _watched(() async {
      await pump();
      await settle();
      judge();
    });
  }

  /// Runs [use], noting what crashes meanwhile.
  Future<void> _watched(Future<void> Function() use) async {
    backend.forget();
    logged.clear();
    final report = FlutterError.onError;
    FlutterError.onError = (details) {
      // Its screen says so; see the check that it does in [pressEach].
      if (!isFailedWrite(details.exception)) {
        note(
          'crashed: ${details.exceptionAsString().split('\n').take(12).join(' ')}'
          '${_place(details)}',
        );
      }
      // The test must hear of it too, or it stops itself.
      report?.call(details);
      tester.takeException();
    };
    try {
      await use();
    } finally {
      FlutterError.onError = report;
    }
  }

  /// Presses every control on the screen, and every one in what that opens.
  /// [reopen] shows the screen afresh; [address] says where the app is. A
  /// control in [known], such as a tab, has been pressed on enough screens.
  Future<void> pressEach({
    required Future<void> Function() reopen,
    required String Function() address,
    required Map<String, int> known,
  }) async {
    final semantics = tester.ensureSemantics();
    try {
      await reopen();
      final home = address();
      final pressed = <String>{};
      var fresh = true;
      for (var press = 0; press < 80; press += 1) {
        await tester.pump();
        final next = _controls
            .where((it) => (known[it.label] ?? 0) < 3)
            .where((it) => !pressed.contains(_kindOf(it.label)))
            .firstOrNull;
        if (next == null) {
          if (fresh) return;
          await reopen();
          fresh = true;
          continue;
        }
        pressed.add(_kindOf(next.label));
        presses.add(next.label);
        fresh = false;
        doing = 'pressing "${next.label}"';
        final after = backend.changed;
        final sofar = problems.length;
        await _press(next.press);
        // No trigger runs here, so once one press has saved something the
        // screen is out of date. What goes wrong then counts only when it also
        // does on a fresh screen.
        if (after && problems.length > sofar) {
          final doubted = problems.sublist(sofar);
          problems.length = sofar;
          await reopen();
          await tester.pump();
          final again = _controls
              .where((it) => it.label == next.label)
              .firstOrNull;
          doing = 'pressing "${next.label}"';
          if (again == null) {
            problems.addAll(doubted);
          } else {
            await _press(again.press);
          }
        }
        if (address() != home) {
          known.update(next.label, (it) => it + 1, ifAbsent: () => 1);
          await reopen();
          fresh = true;
        }
      }
    } finally {
      doing = 'opening it';
      semantics.dispose();
    }
  }

  Future<void> _press(void Function() press) {
    final before = texts;
    return _watched(() async {
      // An error nobody catches would end the test, so it is caught here. The
      // app's last handler treats a failed write the same way.
      runZonedGuarded(press, (error, stack) {
        if (isFailedWrite(error)) return;
        final where = '$stack'.split('\n').where(_ours.hasMatch).firstOrNull;
        note('crashed: ${'$error'.split('\n').first} ($where)');
      });
      await settle();
      judge();
      // A read that fails is judged where every read is made to fail.
      final refused = backend.requests
          .where((it) => it.kind == 'refused')
          .where((it) => it.door == 'call' || it.door == 'commit')
          .where((it) => !it.why.startsWith(_expected[it.name] ?? '\n'))
          .firstOrNull;
      final shown = texts;
      if (refused != null &&
          shown.difference(before).isEmpty &&
          !before.any(_saysRefused.hasMatch) &&
          // A second try is refused in the words of the first, which stay.
          !shown.contains(refused.why.replaceFirst(_refusalCode, '').trim())) {
        note('says nothing though ${refused.name} was refused: ${refused.why}');
      }
    });
  }

  /// Every day of a calendar is one kind of control.
  static String _kindOf(String label) => label.replaceAll(RegExp(r'\d+'), '0');

  /// What was pressed, in order.
  final presses = <String>[];

  /// Widgets every control is made of.
  static final _flutters = RegExp(
    r'^_|^Raw|^(?:Semantics|Focus\w*|Actions?|Shortcuts|Listener|MouseRegion|'
    r'GestureDetector|LayoutBuilder|Builder|Default\w+|Icon\w*|Stack|Column|Row|'
    r'Padding|Expanded|Flexible|Align|Center|SizedBox|Constrained\w+|Tooltip|'
    r'Overlay\w+|Repaint\w+|Indexed\w+|Notification\w+|KeyedSubtree|'
    r'Merge\w+|Exclude\w+|Clip\w+|\w+Transition|Transform|Text|CatchText|Wrap|Flex|'
    r'IgnorePointer|MediaQuery|Theme|Fitted\w+|Fractional\w+|Decorated\w+|Container|Opacity|Animated\w+|TextField\w*)\b',
  );

  static final _ours = RegExp(r'package:catch_(?!test_support)');

  /// The code before the sentence of a refusal: `failed-precondition: `.
  static final _refusalCode = RegExp(r'^[a-z-]+: ');

  /// The widget that drew [node].
  String _maker(SemanticsNode node) {
    String? found;
    void visit(RenderObject object) {
      if (found != null) return;
      if (object.debugSemantics == node) {
        found = _owners(object).join(' in ');
      }
      object.visitChildren(visit);
    }

    visit(tester.binding.renderViews.first);
    return found ?? '${node.rect}';
  }

  /// Everything a screen reader could press, in reading order.
  List<({String label, void Function() press})> get _controls {
    final owner = tester.binding.renderViews.first.owner?.semanticsOwner;
    final found = <({String label, void Function() press})>[];
    void visit(SemanticsNode node) {
      final data = node.getSemanticsData();
      final flags = data.flagsCollection;
      if (data.hasAction(SemanticsAction.tap) && !flags.isTextField) {
        final label = [
          data.label,
          data.value,
          data.tooltip,
        ].where((it) => it.isNotEmpty).join(' ').replaceAll('\n', ' ');
        if (label.trim().isEmpty) {
          final problem = (
            doing: 'reading it aloud',
            what: 'has a control with no name: ${_maker(node)}',
          );
          if (!problems.contains(problem)) problems.add(problem);
        }
        found.add((
          label: label,
          press: () => owner!.performAction(node.id, SemanticsAction.tap),
        ));
      }
      // A merged control is one thing to a screen reader; its parts are in it.
      if (node.mergeAllDescendantsIntoThisNode) return;
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    final root = owner?.rootSemanticsNode;
    if (root != null) visit(root);
    return found;
  }

  /// Opens the screen with [pump] while every request called [name] fails, and
  /// expects it to say so. [usual] is what the screen shows when all is well.
  Future<void> openFailing(
    String name,
    Set<String> usual,
    Future<void> Function() pump,
  ) async {
    final before = _withoutClocks(usual);
    doing = 'failing $name';
    backend.failing = name;
    await _watched(() async {
      await pump();
      await settle();
      Object? thrown;
      while ((thrown = tester.takeException()) != null) {
        note('crashed: ${'$thrown'.split('\n').first}');
      }
      final shown = _withoutClocks(texts);
      final claims = shown
          .difference({...before, ..._notClaims})
          .where(_claimsNothing.hasMatch);
      if (_loading) {
        note('still loading after the load failed');
      } else if (claims.isNotEmpty) {
        note('claims after the load failed: ${claims.take(3).join(' / ')}');
      } else if (!shown.any(_saysFailed.hasMatch)) {
        final gone = before.difference(shown).take(4).join(' / ');
        final instead = shown.difference(before).take(4).join(' / ');
        // A screen that looks the same did not need it: the read belongs to a
        // page underneath, or the app has another place to find it.
        final unnamed = shown
            .difference(before)
            .every((line) => line.startsWith('Organizer'));
        if (gone.isNotEmpty && !(instead.isNotEmpty && unnamed) ||
            instead.isNotEmpty && !unnamed) {
          note('says nothing: "$gone" became "$instead"');
        }
      }
    });
    backend.failing = null;
    doing = 'opening it';
  }

  /// Leaves the screen and waits for what it does on the way out.
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await _quiet();
  }

  static String _place(FlutterErrorDetails details) {
    final frame = '${details.stack}'
        .split('\n')
        .where((line) => line.contains('package:catch_'))
        .where((line) => !line.contains('catch_test_support'))
        .firstOrNull;
    if (frame != null) {
      return ' (${RegExp(r'package:\S+').firstMatch(frame)?.group(0)})';
    }
    // A row that runs off the edge fails while drawing, so its stack names no
    // file of ours: say which widgets it sits in.
    final described = [
      for (final node
          in details.informationCollector?.call() ?? const <DiagnosticsNode>[])
        node.toStringDeep(),
    ].join(' ').replaceAll(RegExp(r'\s+'), ' ');
    final creator = RegExp(
      r'creator: (.*?) parentData:',
    ).firstMatch(described)?.group(1);
    final owners = RegExp(
      r'\b(?:Catch|Host|Event|Program|My|Organizer)\w+',
    ).allMatches(creator ?? '').map((match) => match.group(0)).take(5);
    return owners.isEmpty ? '' : ' (in ${owners.join(' < ')})';
  }

  /// Waits until every request is answered and the screen has drawn it.
  Future<void> settle() async {
    await _quiet();
    // The app tries a failed read again by itself within about two seconds.
    // After that, thirty in all is as long as anyone waits for a screen.
    for (final seconds in const [1, 1, 1, 3, 6, 18]) {
      // A request nobody answers is noted, not waited for again and again.
      if (backend.open > 0 || seconds > 1 && !_loading) return;
      await tester.pump(Duration(seconds: seconds));
      await _quiet();
    }
  }

  bool get _loading =>
      find.byType(CatchLoadingIndicator).hitTestable().evaluate().isNotEmpty ||
      // A placeholder takes no taps, so it is never hit-testable.
      tester.widgetList(find.byType(CatchSkeleton)).any(_placeholder);

  /// A guest may not read an organizer's or event's own record, and the app
  /// answers that refusal by reading the copy made for guests.
  bool _readPublicCopy(String name, Object? sent) {
    final copy = switch (name) {
      'read organizers' => '$sent'.replaceFirst(
        'organizers/',
        'publicOrganizers/',
      ),
      'read events' => '$sent'.replaceFirst('events/', 'publicEvents/'),
      _ => null,
    };
    if (name == 'list events') {
      return backend.requests.any(
        (it) => it.kind == 'ok' && it.name == 'list publicEvents',
      );
    }
    return copy != null &&
        backend.requests.any((it) => it.kind == 'ok' && '${it.sent}' == copy);
  }

  static bool _placeholder(Widget skeleton) =>
      (skeleton as CatchSkeleton).enabled;

  Future<void> _quiet() async {
    var quiet = 0;
    // A busy computer answers late, so waiting is by the clock on the wall.
    final waiting = Stopwatch()..start();
    for (var turn = 0; turn < 400 && quiet < 6;) {
      // The network needs real time; everything else runs on the fake clock.
      if (backend.open > 0) {
        if (waiting.elapsed > const Duration(seconds: 20)) return;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 4)),
        );
        await tester.pump();
        quiet = 0;
      } else {
        turn += 1;
        // A cancelled listener finishes outside the test's clock.
        await tester.runAsync(flushTestEventQueue);
        await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));
        quiet = backend.open > 0 ? 0 : quiet + 1;
      }
    }
  }

  /// Notes everything wrong with the screen as it stands.
  /// Some of this screen comes from another company's service.
  var _outside = false;

  /// Text that may wrap but has less room than its longest word, so the word
  /// itself is cut in two. Nothing overflows, so nothing else reports it. A
  /// link or an address is one long word that may break anywhere.
  Set<String> get _brokenWords {
    final found = <String>{};
    void visit(RenderObject object) {
      if (object is RenderParagraph &&
          object.hasSize &&
          object.softWrap &&
          object.maxLines != 1 &&
          object.size.width + 0.5 <
              object.getMinIntrinsicWidth(double.infinity)) {
        final text = object.text.toPlainText().replaceAll('\n', ' ');
        if (text.split(' ').every((word) => word.length < 16)) {
          found.add(
            '"$text" in ${object.size.width.round()} px '
            '(in ${_owners(object).join(' < ')})',
          );
        }
      }
      // Skips what is behind another page.
      object.visitChildrenForSemantics(visit);
    }

    tester.binding.renderViews.forEach(visit);
    return found;
  }

  /// The widgets that drew [object], nearest first.
  static List<String> _owners(RenderObject object) {
    final makers = <String>[];
    (object.debugCreator as DebugCreator?)?.element.visitAncestorElements((
      element,
    ) {
      final name = '${element.widget.runtimeType}';
      if (!_flutters.hasMatch(name)) makers.add(name);
      return makers.length < 6;
    });
    return makers;
  }

  void judge() {
    sectionsOffTheirEdge(tester).forEach(note);
    for (final text in _brokenWords) {
      note('breaks a word in two: $text');
    }
    Object? thrown;
    while ((thrown = tester.takeException()) != null) {
      note('crashed: ${'$thrown'.split('\n').first}');
    }
    for (final (:door, :name, :sent, :kind, :why) in backend.requests) {
      final refused = kind == 'broken' || kind == 'refused';
      // Another company's service, which no test may reach.
      if (kind == 'outside') _outside = true;
      final typed = door == 'call' && doing != 'opening it';
      if (kind == 'refused' &&
          (mayBeRefused && why.startsWith('permission-denied') ||
              why.startsWith(_expected[name] ?? '\n'))) {
        continue;
      }
      if (refused &&
          !_readPublicCopy(name, sent) &&
          (!typed || kind == 'broken' || why.startsWith('invalid'))) {
        final body = '$sent';
        note(
          '$name $kind: ${why.trim()}'
          '${sent == null ? '' : ' | sent ${body.length > 1500 ? body.substring(0, 1500) : body}'}',
        );
      }
    }
    for (final name in backend.waiting) {
      note('$name was never answered');
    }
    for (final line in logged) {
      // A refused request is noted above, with what was sent.
      if (mayBeRefused ||
          !line.startsWith('  error=') ||
          _fromRequest.hasMatch(line)) {
        continue;
      }
      final last = backend.requests.lastOrNull;
      note(
        'logged: ${line.trim().split('\n').take(3).join(' ')}'
        '${last == null ? '' : ' | after ${last.name} ${last.kind} ${last.why}, sent ${last.sent}'}',
      );
    }
    // Refusing what a person did, and saying so, is an answer.
    final answered =
        doing != 'opening it' &&
        backend.requests.any((request) => request.kind != 'ok');
    for (final error in tester.widgetList(find.byType(CatchErrorState))) {
      if (_outside || mayBeRefused || answered) break;
      final CatchErrorState(:title, :message) = error as CatchErrorState;
      note('shows an error: $title. $message');
    }
    // What was just saved shows once a trigger has copied it; none runs here.
    if (_loading && !backend.changed) note('still loading after 30 seconds');
    final shown = texts;
    for (final text in shown) {
      if (_oddText.hasMatch(text)) note('odd text: $text');
    }
    if (shown.isEmpty) note('the screen is blank');
  }

  /// Every line of text on the screen.
  Set<String> get texts => {
    for (final element in find.byType(RichText).evaluate())
      if ((element.widget as RichText).text.toPlainText(
            includePlaceholders: false,
          )
          case final text when text.trim().isNotEmpty)
        text,
  };
}
