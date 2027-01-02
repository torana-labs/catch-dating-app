// GENERATED CODE - DO NOT MODIFY BY HAND.
// Copied into tool/catch_ui_lints_probe by check_catch_ui_lints.sh.
import 'package:material_ui/material_ui.dart';

class GeneratedCatchUiLintProbe extends StatelessWidget {
  const GeneratedCatchUiLintProbe({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        // catch.badge: catch_no_raw_material_control
        Badge(label: const Text('1')),
        // catch.button: catch_no_raw_button_control
        ElevatedButton(onPressed: null, child: const Text('x')),
        // catch.checkbox: catch_no_raw_material_control
        Checkbox(value: false, onChanged: (_) {}),
        // catch.chip: catch_no_raw_material_control
        Chip(label: const Text('x')),
        // catch.confirm_dialog: catch_no_raw_material_control
        AlertDialog(),
        // catch.field: catch_no_raw_button_control
        TextField(),
        // catch.index_row: catch_no_raw_material_control
        ListTile(),
        // catch.loading_indicator: catch_no_raw_material_control
        CircularProgressIndicator(),
        // catch.menu: catch_no_raw_button_control
        PopupMenuButton<void>(itemBuilder: (_) => const []),
        // catch.meter: catch_no_raw_material_control
        LinearProgressIndicator(),
        // catch.range_slider: catch_no_raw_button_control
        Slider(value: 0.5, onChanged: (_) {}),
        // catch.screen_body: catch_no_raw_material_control
        RefreshIndicator(onRefresh: () async {}, child: const SizedBox()),
        // catch.surface: catch_no_raw_material_control
        Card(child: const SizedBox()),
        // catch.tab_rail: catch_no_raw_material_control
        TabBar(tabs: const []),
        // catch.toggle: catch_no_raw_button_control
        Switch(value: false, onChanged: (_) {}),
        // catch.top_bar: catch_no_raw_material_control
        AppBar(),
      ],
    );
  }
}
