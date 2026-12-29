import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/strings.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/palette.dart';
import '../../widgets/blur_header.dart';
import '../../widgets/liva_icons.dart';

class ReleaseHistoryView extends StatefulWidget {
  const ReleaseHistoryView({super.key});

  @override
  State<ReleaseHistoryView> createState() => _ReleaseHistoryViewState();
}

class _ReleaseHistoryViewState extends State<ReleaseHistoryView> {
  @override
  Widget build(BuildContext context) {
    final hp = MediaQuery.sizeOf(context).width < 360 ? 18.0 : 24.0;

    return Scaffold(
      backgroundColor: P.bg,
      body: Stack(
        children: [
          Positioned.fill(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                hp,
                MediaQuery.paddingOf(context).top + 82,
                hp,
                MediaQuery.paddingOf(context).bottom + 36,
              ),
              children: [
                _ReleaseCard(
                  version: '1.0.5',
                  title: tr('release_105_title'),
                  changes: [
                    tr('release_105_1'),
                    tr('release_105_2'),
                    tr('release_105_3'),
                    tr('release_105_4'),
                  ],
                ),
                const SizedBox(height: 34),
                _ReleaseCard(
                  version: '1.0.0',
                  title: tr('release_100_title'),
                  changes: [
                    tr('release_100_1'),
                    tr('release_100_2'),
                    tr('release_100_3'),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: BlurHeader(
              child: SafeArea(
                bottom: false,
                child: SizedBox(
                  height: 66,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: hp - 4),
                    child: Row(
                      children: [
                        _BackButton(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            Navigator.of(context).maybePop();
                          },
                        ),
                        Expanded(
                          child: Text(
                            tr('release_history'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: P.text,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 42),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isFa = AppSettings.instance.isFa;
    return Material(
      color: P.surface,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Center(
            child: LivaIconView(
              isFa ? LivaIcons.arrowRight : LivaIcons.arrowLeft,
              size: 21,
              color: P.text,
            ),
          ),
        ),
      ),
    );
  }
}

class _ReleaseCard extends StatelessWidget {
  const _ReleaseCard({
    required this.version,
    required this.title,
    required this.changes,
  });
  final String version;
  final String title;
  final List<String> changes;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'v$version',
        style: TextStyle(
          color: P.text,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          fontFamily: 'inter',
        ),
      ),
      const SizedBox(height: 8),
      Text(
        '$title\n${changes.join('\n')}',
        style: TextStyle(color: P.textSec, fontSize: 14, height: 1.9),
      ),
    ],
  );
}
