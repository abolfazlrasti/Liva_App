import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../routes/routes.dart';
import '../ui/navigation/navigation_bar.dart';
import '../ui/welcome/welcome_view.dart';
import 'notifications/notifications.dart';
import 'settings/app_settings.dart';
import 'theme/app_theme.dart';
import 'theme/palette.dart';

class LivaApp extends StatefulWidget {
  const LivaApp({super.key});

  @override
  State<LivaApp> createState() => _LivaAppState();
}

class _LivaAppState extends State<LivaApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Ask for notification / alarm permission after the first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (AppSettings.instance.notificationsEnabled) {
        Notifications.instance.requestPermissions();
      }
    });
  }


  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;

    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Liva',
          themeMode: settings.themeMode,
          theme: AppTheme.build(PaletteData.light, fa: settings.isFa),
          darkTheme: AppTheme.build(PaletteData.dark, fa: settings.isFa),
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: AppTheme.overlay(P.current),
              child: MediaQuery(
                // Limit system font scaling so layouts do not break.
                data: mq.copyWith(
                  textScaler: mq.textScaler.clamp(
                    minScaleFactor: 0.9,
                    maxScaleFactor: 1.25,
                  ),
                ),
                child: Directionality(
                  textDirection: settings.direction,
                  child: child!,
                ),
              ),
            );
          },
          home: settings.welcomeSeen
              ? const Navigationbarview()
              : const WelcomeView(),
          routes: routes,
        );
      },
    );
  }
}
