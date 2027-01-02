import 'package:catch_ui/src/patterns/catch_data.dart';
import 'package:catch_ui/src/patterns/catch_page_body.dart';
import 'package:catch_ui/src/patterns/catch_page_body_size.dart';
import 'package:catch_ui/src/patterns/catch_skeleton.dart';
import 'package:flutter/widgets.dart';

/// A page body for data that has to be read: loading, empty, failed or the
/// page's [sectionsBuilder], whichever [data] says.
///
/// Only the first load is loading: a refresh hands over the value it still has
/// and stays [CatchData.ready].
///
/// Loading draws the same [sectionsBuilder] from [sample] as grey shapes, so nobody
/// draws a loading layout and it can't drift from the page. Nothing in it can
/// be tapped or is read aloud.
///
/// The page spaces the sections (`CatchPageBody.sections`). An empty or failed
/// page centers what it says; under a [header] it follows the header.
class CatchDataBody<T> extends StatelessWidget {
  const CatchDataBody({
    super.key,
    required this.data,
    required this.sample,
    required this.sectionsBuilder,
    this.asideBuilder,
    this.stackedBuilder,
    this.header,
    this.lane = CatchPageBodySize.full,
  });

  final CatchData<T> data;

  /// Data of the usual shape and length, with stand-in words
  /// (`CatchSkeleton.sampleRecordTitle` and its like). Never shown as text.
  final T sample;

  final List<Widget> Function(T value) sectionsBuilder;

  /// The second column of a wide page.
  final List<Widget> Function(T value)? asideBuilder;

  /// The whole page where there is no room for a second column. Without it the
  /// second column follows the first.
  final List<Widget> Function(T value)? stackedBuilder;

  /// What stays and works in every state, above the sections: the period of a
  /// report, or a heading that is known before the rest.
  final Widget? header;

  /// How wide the content runs: the reading lane for a form or for reading.
  final CatchPageBodySize lane;

  @override
  Widget build(BuildContext context) {
    final header = this.header;
    switch (data) {
      case CatchDataReady<T>(:final value):
        return CatchPageBody.sections(
          [?header, ...sectionsBuilder(value)],
          lane: lane,
          aside: asideBuilder?.call(value) ?? const [],
          stacked: switch (stackedBuilder) {
            final stacked? => [?header, ...stacked(value)],
            null => null,
          },
        );
      case CatchDataLoading<T>():
        return CatchPageBody.sections(
          [
            ?header,
            for (final section in sectionsBuilder(sample))
              CatchSkeleton.content(child: section),
          ],
          lane: lane,
          aside: [
            for (final section
                in asideBuilder?.call(sample) ?? const <Widget>[])
              CatchSkeleton.content(child: section),
          ],
          stacked: switch (stackedBuilder) {
            final stacked? => [
              ?header,
              for (final section in stacked(sample))
                CatchSkeleton.content(child: section),
            ],
            null => null,
          },
        );
      case CatchDataEmpty<T>(:final Widget state) ||
          CatchDataFailed<T>(:final Widget state):
        return header == null
            ? state
            : CatchPageBody.sections([header, state], lane: lane);
    }
  }
}
