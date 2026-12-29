import 'package:material_ui/material_ui.dart';

import '../../core/l10n/strings.dart';
import '../../core/services/update_service.dart';
import '../../core/theme/palette.dart';
import '../../widgets/glass_panel.dart';

Future<void> showUpdateSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _UpdateSheet(),
    );

class _UpdateSheet extends StatefulWidget {
  const _UpdateSheet();
  @override
  State<_UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends State<_UpdateSheet> {
  bool _busy = false;
  double? _progress;
  String? _message;
  UpdateRelease? _release = UpdateService.availableUpdate.value;

  void _update(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  Future<void> _check() async {
    _update(() {
      _busy = true;
      _message = null;
    });
    final result = await UpdateService.check();
    _update(() {
      _busy = false;
      _release = result.release;
      _message = switch (result.status) {
        UpdateStatus.upToDate => tr('up_to_date'),
        UpdateStatus.failed => tr('update_failed'),
        UpdateStatus.available => null,
      };
    });
  }

  Future<void> _install() async {
    _update(() {
      _busy = true;
      _progress = 0;
      _message = null;
    });
    try {
      await UpdateService.downloadAndInstall(
        _release!,
        onProgress: (received, total, _) =>
            _update(() => _progress = total > 0 ? received / total : null),
      );
    } catch (e) {
      _update(() => _message = e.toString());
    }
    _update(() {
      _busy = false;
      _progress = null;
    });
  }

  Widget _toggle(String title, bool value, Future<void> Function(bool) save) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(
          tr(title),
          style: TextStyle(
            color: P.text,
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        value: value,
        onChanged: (v) async {
          await save(v);
          _update(() {});
        },
      );

  @override
  Widget build(BuildContext context) {
    final release = _release;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        8,
        0,
        8,
        MediaQuery.viewPaddingOf(context).bottom + 8,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: GlassPanel(
          radius: 28,
          child: Material(
            type: MaterialType.transparency,
            child: SafeArea(
              top: false,
              bottom: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: P.ov(0.24),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      tr('update_center'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: P.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _toggle(
                      'update_auto',
                      UpdateService.autoCheck,
                      UpdateService.setAutoCheck,
                    ),
                    _toggle('update_beta', UpdateService.includeBeta, (
                      v,
                    ) async {
                      await UpdateService.setIncludeBeta(v);
                      UpdateService.availableUpdate.value = null;
                      _release = null;
                    }),
                    if (release != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        '${tr('update_available')} v${release.version}',
                        style: TextStyle(
                          color: P.text,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (release.notes.isNotEmpty)
                        Text(
                          release.notes,
                          maxLines: 6,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: P.textSec,
                            fontSize: 13,
                            height: 1.7,
                          ),
                        ),
                    ],
                    if (_message != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          _message!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: P.textSec, fontSize: 13),
                        ),
                      ),
                    if (_progress != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: LinearProgressIndicator(
                          value: _progress,
                          color: P.text,
                          backgroundColor: P.field,
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    const SizedBox(height: 16),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: P.text,
                        foregroundColor: P.onAccent,
                        disabledBackgroundColor: P.raised,
                        minimumSize: const Size.fromHeight(50),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: _busy
                          ? null
                          : (release == null ? _check : _install),
                      child: _busy && _progress == null
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: P.text,
                              ),
                            )
                          : Text(
                              tr(
                                release == null
                                    ? 'check_update'
                                    : 'update_download',
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
