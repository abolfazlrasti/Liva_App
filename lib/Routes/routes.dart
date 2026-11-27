import 'package:material_ui/material_ui.dart';

import '../ui/Dashbord/dashboard_view.dart';
import '../ui/Gym/gym_view.dart';
import '../ui/Money/money_view.dart';
import '../ui/calender/calendar_view.dart';
import '../ui/daily/daily_view.dart';
import '../ui/deadline/deadline_view.dart';
import '../ui/navigation/navigation_bar.dart';
import '../ui/settings/settings_view.dart';
import '../ui/shopping/shopping_view.dart';
import '../ui/style/style_view.dart';

/// Every page of the app, by route name.
final Map<String, WidgetBuilder> routes = {
  Navigationbarview.routeName: (context) => const Navigationbarview(),
  DashbordView.routeName: (context) => const DashbordView(),
  DailyView.routeName: (context) => const DailyView(),
  CalendarView.routeName: (context) => const CalendarView(),
  ShoppingView.routeName: (context) => const ShoppingView(),
  Moneyview.routeName: (context) => const Moneyview(),
  DeadlineView.routeName: (context) => const DeadlineView(),
  GymView.routeName: (context) => const GymView(),
  StyleView.routeName: (context) => const StyleView(),
  SettingsView.routeName: (context) => const SettingsView(),
};
