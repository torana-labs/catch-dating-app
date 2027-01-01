import 'package:catch_host_app/live/formats/formats_crawl_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Changing a stop on the night, in a sheet over the board: the new place and
/// its address, the message everyone booked will get, and Change and tell
/// everyone.
///
/// The sheet holds only the text being typed; the screen sends the change.
class HostFormatsCrawlChangeSheet extends StatefulWidget {
  const HostFormatsCrawlChangeSheet({
    super.key,
    required this.stop,
    required this.number,
    required this.onChange,
    this.sending = false,
    this.error,
  });

  /// The stop as tonight runs it now.
  final HostFormatsStop stop;

  /// Its place on the route, counted from one.
  final int number;

  /// Sends the new title, address and the message everyone gets.
  final void Function(String title, String? address, String message) onChange;
  final bool sending;

  /// Why the last change did not go through.
  final Object? error;

  @override
  State<HostFormatsCrawlChangeSheet> createState() =>
      _HostFormatsCrawlChangeSheetState();
}

class _HostFormatsCrawlChangeSheetState
    extends State<HostFormatsCrawlChangeSheet> {
  late String _title = widget.stop.stop.title;
  late String _address = widget.stop.address ?? '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = _title.trim();
    final address = _address.trim();
    final place = address.isEmpty
        ? title
        : l10n.hostFormatsMovePlace(stop: title, address: address);
    final message = l10n.hostFormatsStopChangedMessage(
      number: widget.number,
      place: place,
    );
    return CatchFormScope(
      limits: _limits,
      child: CatchSheet.sections(
        [
          CatchSection(
            children: [
              CatchTextField(
                key: const ValueKey<String>('formats-crawl-change-title'),
                field: _StopField.title,
                label: l10n.hostFormatsStopChangePlace,
                value: _title,
                onChanged: (value) => setState(() => _title = value),
              ),
              CatchTextField(
                key: const ValueKey<String>('formats-crawl-change-address'),
                field: _StopField.address,
                label: l10n.hostFormatsStopChangeAddress,
                value: _address,
                optional: true,
                onChanged: (value) => setState(() => _address = value),
              ),
            ],
          ),
          CatchMessagePreview(
            title: l10n.hostFormatsPreviewTitle,
            text: message,
          ),
        ],
        key: const ValueKey<String>('formats-crawl-change-sheet'),
        title: l10n.hostFormatsStopChangeTitle(number: widget.number),
        primary: CatchDockAction(
          key: const ValueKey<String>('formats-crawl-change-send'),
          label: l10n.hostFormatsStopChangeSend,
          loading: widget.sending,
          onPressed: title.isEmpty
              ? null
              : () => widget.onChange(
                  title,
                  address.isEmpty ? null : address,
                  message,
                ),
        ),
        error: switch (widget.error) {
          null => null,
          final error => appErrorMessage(
            error,
            l10n: l10n,
            context: AppErrorContext.event,
          ),
        },
      ),
    );
  }
}

enum _StopField { title, address }

final _limits = <Object, CatchFieldLimits>{
  _StopField.title: CatchContractConstraints
      .changeEventCrawlStopCallablePayloadStopTitle
      .limits,
  _StopField.address: CatchContractConstraints
      .changeEventCrawlStopCallablePayloadStopAddress
      .limits,
};
