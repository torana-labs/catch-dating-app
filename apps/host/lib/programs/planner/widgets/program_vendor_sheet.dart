import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What to do with a car company.
enum HostProgramVendorAction { shareRunSheet, checkBill }

/// One car company: send it its trips, or check its bill against them.
class HostProgramVendorSheet extends StatelessWidget {
  const HostProgramVendorSheet({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.standard(
      key: const ValueKey<String>('host-program-vendor-sheet'),
      title: name,
      child: CatchSection(
        children: [
          CatchIndexRow(
            key: const ValueKey<String>('host-program-vendor-share'),
            icon: CatchIcons.share,
            title: l10n.hostProgramVendorShare,
            subtitle: l10n.hostProgramVendorShareBody,
            end: const CatchRowEnd.opens(),
            onTap: () => Navigator.of(
              context,
            ).pop(HostProgramVendorAction.shareRunSheet),
          ),
          CatchIndexRow(
            key: const ValueKey<String>('host-program-vendor-bill'),
            icon: CatchIcons.receipt,
            title: l10n.hostProgramVendorBill,
            subtitle: l10n.hostProgramVendorBillBody,
            end: const CatchRowEnd.opens(),
            onTap: () =>
                Navigator.of(context).pop(HostProgramVendorAction.checkBill),
          ),
        ],
      ),
    );
  }
}
