import 'package:material_ui/material_ui.dart';

import '../core/l10n/strings.dart';
import '../core/theme/palette.dart';
import '../data/backup/liv_crypto.dart';
import 'glass_panel.dart';

/// Asks for the backup password. With [confirm] it is typed twice.
/// Returns null when the user cancels.
class PasswordDialog extends StatefulWidget {
  final bool confirm;

  const PasswordDialog({super.key, required this.confirm});

  @override
  State<PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<PasswordDialog> {
  final TextEditingController _first = TextEditingController();
  final TextEditingController _second = TextEditingController();
  bool _hidden = true;
  String? _error;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  void _submit() {
    final password = _first.text;
    if (widget.confirm) {
      if (password.runes.length < LivCrypto.minPasswordLength) {
        setState(() => _error = tr('backup_pass_short'));
        return;
      }
      if (password != _second.text) {
        setState(() => _error = tr('backup_pass_mismatch'));
        return;
      }
    } else if (password.isEmpty) {
      return;
    }
    Navigator.pop(context, password);
  }

  Widget _field(TextEditingController controller, String hint, bool last) {
    OutlineInputBorder edge(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: c),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: TextField(
        controller: controller,
        obscureText: _hidden,
        autofocus: controller == _first,
        autocorrect: false,
        enableSuggestions: false,
        textDirection: TextDirection.ltr,
        textInputAction: last ? TextInputAction.done : TextInputAction.next,
        onSubmitted: last ? (_) => _submit() : null,
        cursorColor: P.text,
        style: TextStyle(color: P.text, fontSize: 17),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: P.textDim),
          filled: true,
          fillColor: P.ov(0.07),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 18,
          ),
          enabledBorder: edge(Colors.transparent),
          focusedBorder: edge(P.ov(0.35)),
          suffixIcon: controller == _first
              ? IconButton(
                  tooltip: tr(_hidden ? 'backup_show' : 'backup_hide'),
                  onPressed: () => setState(() => _hidden = !_hidden),
                  icon: Icon(
                    _hidden
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                    color: P.textSec,
                  ),
                )
              : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ButtonStyle pill(Color back, Color front) => FilledButton.styleFrom(
      backgroundColor: back,
      foregroundColor: front,
      minimumSize: const Size.fromHeight(52),
      shape: const StadiumBorder(),
    );
    return GlassDialog(
      title: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: P.ov(0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.lock_rounded, color: P.text, size: 26),
          ),
          const SizedBox(height: 14),
          Text(tr('backup_pass_title'), textAlign: TextAlign.center),
        ],
      ),
      content: SizedBox(
        width: 300,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.confirm)
              Text(
                tr('backup_pass_warning'),
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.7, color: P.textSec),
              ),
            _field(_first, tr('backup_pass_hint'), !widget.confirm),
            if (widget.confirm) _field(_second, tr('backup_pass_again'), true),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: P.red),
              ),
            ],
          ],
        ),
      ),
      actions: [
        SizedBox(
          width: 300,
          child: Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: pill(P.ov(0.08), P.text),
                  onPressed: () => Navigator.pop(context),
                  child: Text(tr('cancel')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: pill(P.accent, P.onAccent),
                  onPressed: _submit,
                  child: Text(tr('backup_continue')),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
