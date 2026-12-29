import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/calendar/liva_calendar.dart';
import '../../core/l10n/strings.dart';
import '../../core/settings/fx.dart';
import '../../core/theme/palette.dart';
import '../../core/voice/voice_controller.dart';
import '../../core/voice/voice_parser.dart';
import '../../widgets/glass_panel.dart' show NavGlass;
import 'voice_sheet.dart';

/// The panel that grows out of «+», just above the bottom bar.
class VoiceDock extends StatefulWidget {
  const VoiceDock({super.key, required this.controller});

  final VoiceController controller;

  @override
  State<VoiceDock> createState() => _VoiceDockState();
}

class _VoiceDockState extends State<VoiceDock> with TickerProviderStateMixin {
  late final _open = AnimationController(
    vsync: this,
    duration: Fx.d(460),
    reverseDuration: Fx.d(220),
  );
  late final _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  VoiceController get v => widget.controller;

  @override
  void initState() {
    super.initState();
    v.addListener(_sync);
  }

  void _sync() {
    if (v.active) {
      _open.forward();
    } else {
      _open.reverse();
    }
    final moving = v.phase != VoicePhase.idle && v.phase != VoicePhase.review;
    if (moving && !_wave.isAnimating) _wave.repeat();
    if (!moving) _wave.stop();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    v.removeListener(_sync);
    _open.dispose();
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _open,
      builder: (context, child) {
        if (_open.isDismissed) return const SizedBox.shrink();
        final grow = Curves.easeOutBack.transform(_open.value);
        final corner = AlignmentDirectional.bottomEnd.resolve(
          Directionality.of(context),
        );
        return Opacity(
          opacity: Curves.easeOut.transform(_open.value),
          child: Transform.translate(
            offset: Offset(0, 24 * (1 - grow)),
            child: Transform.scale(
              scale: 0.3 + 0.7 * grow,
              alignment: corner,
              child: child,
            ),
          ),
        );
      },
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: NavGlass(
            radius: BorderRadius.circular(32),
            child: Material(
              type: MaterialType.transparency,
              child: AnimatedSize(
                duration: Fx.d(320),
                curve: Curves.easeOutCubic,
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: double.infinity,
                  child: v.phase == VoicePhase.review
                      ? _review()
                      : _listening(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _listening() {
    final working = v.phase == VoicePhase.working;
    final title = working
        ? voiceText('در حال پردازش…', 'Processing…')
        : v.willCancel
        ? voiceText('رها کن تا لغو شود', 'Release to cancel')
        : v.phase == VoicePhase.recording
        ? voiceText('دارم گوش می‌کنم', 'Listening')
        : voiceText('آماده‌سازی…', 'Getting ready…');
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: TextStyle(
              color: v.willCancel ? P.red : P.text,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(
            height: 76,
            width: double.infinity,
            child: AnimatedBuilder(
              animation: Listenable.merge([_wave, v.level]),
              builder: (context, _) => CustomPaint(
                painter: _WavePainter(
                  phase: _wave.value,
                  level: working ? 0.22 : v.level.value,
                  color: v.willCancel ? P.red : P.text,
                ),
              ),
            ),
          ),
          if (v.handsFree && v.phase == VoicePhase.recording) ...[
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: P.red,
                foregroundColor: Colors.white,
                minimumSize: const Size(150, 48),
                shape: const StadiumBorder(),
              ),
              onPressed: v.release,
              icon: const Icon(Icons.stop_rounded),
              label: Text(voiceText('توقف', 'Stop')),
            ),
            const SizedBox(height: 4),
          ] else
            Text(
              working
                  ? voiceText('همه‌چیز روی گوشی انجام می‌شود', 'All on device')
                  : voiceText(
                      'دکمه را رها کن · برای لغو بالا بکش',
                      'Release to finish · slide up to cancel',
                    ),
              style: TextStyle(color: P.textSec, fontSize: 12),
            ),
        ],
      ),
    );
  }

  Widget _review() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      voiceText('بررسی کن', 'Review'),
                      style: TextStyle(
                        color: P.text,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      voiceText(
                        '${numText(v.drafts.length)} مورد · تیک برای ثبت',
                        '${v.drafts.length} items · ✓ to add',
                      ),
                      style: TextStyle(color: P.textSec, fontSize: 12),
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  backgroundColor: P.field,
                  foregroundColor: P.text,
                  shape: const StadiumBorder(),
                ),
                onPressed: () => v.press(fromPanel: true),
                icon: const Icon(Icons.mic_rounded, size: 18),
                label: Text(voiceText('ادامه', 'Add more')),
              ),
              IconButton(
                tooltip: voiceText('بستن', 'Close'),
                onPressed: v.close,
                icon: Icon(Icons.close_rounded, color: P.textSec, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (v.message != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Text(
                v.transcript.isEmpty
                    ? v.message!
                    : '${v.message}\n«${v.transcript}»',
                textAlign: TextAlign.center,
                style: TextStyle(color: P.text, fontSize: 14, height: 1.8),
              ),
            ),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.45,
            ),
            child: ListView.builder(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: v.drafts.length,
              itemBuilder: (context, index) => _card(v.drafts[index], index),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(VoiceDraft d, int index) {
    final i = d.item;
    final icon = switch (i.kind) {
      VoiceKind.activity => Icons.event_available_rounded,
      VoiceKind.shopping => Icons.shopping_bag_rounded,
      VoiceKind.deadline => Icons.flag_rounded,
      VoiceKind.expense => Icons.north_east_rounded,
      VoiceKind.income => Icons.south_west_rounded,
    };
    final tint = switch (i.kind) {
      VoiceKind.activity => const Color(0xFF7AA2FF),
      VoiceKind.shopping || VoiceKind.income => const Color(0xFF62D49F),
      VoiceKind.deadline => const Color(0xFFFBBF24),
      VoiceKind.expense => const Color(0xFFFF7A75),
    };
    final details = [
      if (i.group != null) '${voiceText('مجموعه', 'Set')}: ${i.group}',
      if (i.repeat > 0)
        tr(
          const [
            'rep_daily',
            'rep_weekly',
            'rep_monthly',
            'rep_yearly',
          ][i.repeat - 1],
        ),
      if (i.remind > 0 && i.minutes != null)
        i.remind == 5
            ? voiceText('زنگ هشدار', 'Alarm')
            : voiceText('یادآور', 'Reminder'),
      voiceKindName(i.kind),
      if (i.kind != VoiceKind.shopping) _day(d.date),
      if (i.minutes != null &&
          (i.kind == VoiceKind.activity || i.kind == VoiceKind.deadline))
        voiceTime(i.minutes!),
      if (i.amount != null && i.kind != VoiceKind.shopping)
        '${numText(_grouped(i.amount!))} ${voiceText('تومان', 'T')}',
      if (i.kind == VoiceKind.shopping)
        '${numText(i.quantity == i.quantity.round() ? i.quantity.round() : i.quantity)} ${tr('unit_${switch (i.unit) {
          'gram' => 'g',
          'liter' => 'l',
          _ => i.unit,
        }}')}',
    ].join(' · ');
    // Cards arrive one after another.
    return TweenAnimationBuilder<double>(
      key: ObjectKey(d),
      tween: Tween(begin: 0, end: 1),
      duration: Fx.d(260 + 90 * math.min(index, 6)),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - t)),
          child: child,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Material(
          color: P.field,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () => openVoiceDraft(context, v, d),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 4, 8),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: tint.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(icon, color: d.valid ? tint : P.red, size: 21),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          i.title.isEmpty ? voiceKindName(i.kind) : i.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: P.text,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          details,
                          style: TextStyle(color: P.textSec, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: voiceText('حذف', 'Remove'),
                    onPressed: () => v.remove(d),
                    icon: Icon(Icons.close_rounded, color: P.textDim, size: 18),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _day(Jalali date) {
    final diff = date.julianDayNumber - Jalali.now().julianDayNumber;
    if (diff == 0) return voiceText('امروز', 'Today');
    if (diff == 1) return voiceText('فردا', 'Tomorrow');
    return numText('${date.month}/${date.day}');
  }

  String _grouped(int n) =>
      '$n'.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
}

class _WavePainter extends CustomPainter {
  _WavePainter({required this.phase, required this.level, required this.color});

  final double phase, level;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const bars = 33;
    final gap = size.width / bars;
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.min(4, gap * 0.45);
    for (var b = 0; b < bars; b++) {
      // Taller in the middle, rippling outwards.
      final away = (b - bars ~/ 2).abs() / (bars / 2);
      final ripple = 0.5 + 0.5 * math.sin(2 * math.pi * (phase * 2 - away * 2));
      final h =
          4 +
          (size.height - 16) *
              (1 - away * away) *
              (0.08 + level) *
              (0.35 + 0.65 * ripple);
      final height = math.min(h, size.height - 8);
      final x = gap * (b + 0.5);
      paint.color = color.withValues(alpha: 1 - away * 0.7);
      canvas.drawLine(
        Offset(x, (size.height - height) / 2),
        Offset(x, (size.height + height) / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.phase != phase || old.level != level || old.color != color;
}
