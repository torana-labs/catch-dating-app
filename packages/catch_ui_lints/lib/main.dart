import 'package:analysis_server_plugin/plugin.dart';
import 'package:analysis_server_plugin/registry.dart';

import 'src/catch_architecture_rules.dart';
import 'src/catch_empty_state_rule.dart';
import 'src/catch_loading_outline_rule.dart';
import 'src/catch_page_scroll_owner_rule.dart';
import 'src/catch_row_ownership_rules.dart';
import 'src/catch_top_bar_button_rule.dart';
import 'src/catch_ui_rules.dart';
import 'src/catch_view_switch_rule.dart';

final plugin = _CatchUiLintsPlugin();

class _CatchUiLintsPlugin extends Plugin {
  @override
  String get name => 'catch_ui_lints';

  @override
  void register(PluginRegistry registry) {
    registry.registerWarningRule(CatchUiLayoutRules());
    registry.registerWarningRule(CatchFeedbackRules());
    registry.registerWarningRule(CatchRowOwnershipRules());
    registry.registerWarningRule(CatchArchitectureRules());
    registry.registerWarningRule(CatchViewSwitchRule());
    registry.registerWarningRule(CatchTopBarButtonRule());
    registry.registerWarningRule(CatchPageScrollOwnerRule());
    registry.registerWarningRule(CatchEmptyStateRule());
    registry.registerWarningRule(CatchLoadingOutlineRule());
  }
}
