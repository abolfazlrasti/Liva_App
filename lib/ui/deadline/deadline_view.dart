import '../../core/settings/fx.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/calendar/liva_calendar.dart';

import '../../core/navigation/page_actions.dart';
import '../../core/utils/format.dart';
import '../../core/utils/layout.dart';
import '../../data/stores/deadline_store.dart';
import '../../widgets/blur_header.dart';
import '../../widgets/collapsible_header.dart';
import 'deadline_sheet.dart';

import 'dart:async';

import '../../core/theme/palette.dart';
import '../../core/l10n/strings.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/detail_parts.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/app_motion.dart';
import '../../widgets/swipe_tile.dart';
import '../../widgets/undo_snackbar.dart';
import '../../core/settings/app_settings.dart';
import '../../widgets/liva_icons.dart';

// ---------------------------------------------------------------------------
// Colors (same as the Daily page)
// ---------------------------------------------------------------------------

Color get _background => P.bg;
Color get _card => P.surface;
Color get _chip => P.raised;
Color get _primary => P.text;
Color get _secondary => P.textSec;
Color get _muted => P.textDim;
const _red = Color(0xFFFF7777);
Color get _border => P.ov(0.08);

/// Space kept free at the bottom so the list never hides under the nav bar.

// ---------------------------------------------------------------------------
// Page
// ---------------------------------------------------------------------------

class DeadlineView extends StatefulWidget {
  static String routeName = '/Deadline';

  const DeadlineView({super.key});

  @override
  State<DeadlineView> createState() => _DeadlineViewState();
}

class _DeadlineViewState extends State<DeadlineView> {
  final DeadlineStore _store = DeadlineStore.instance;

  String? _filter; // a category the user made; null = all
  bool _showCompleted = false;
  double _headerHeight = 150;

  @override
  void initState() {
    super.initState();
    _store.addListener(_onStoreChanged);
    unawaited(_store.load());
    PageActions.register(DeadlineView.routeName, _openSheet);
  }

  void _openSheet() => DeadlineSheet.open(context);

  @override
  void dispose() {
    _store.removeListener(_onStoreChanged);
    PageActions.unregister(DeadlineView.routeName, _openSheet);
    super.dispose();
  }

  void _onStoreChanged() {
    if (mounted) setState(() {});
  }

  int _monthIndex(Jalali d) => d.year * 12 + d.month - 1;

  int _compare(Deadline a, Deadline b) {
    final c = a.date.toDateTime().compareTo(b.date.toDateTime());
    if (c != 0) return c;
    final at = a.time == null ? 24 * 60 : a.time!.hour * 60 + a.time!.minute;
    final bt = b.time == null ? 24 * 60 : b.time!.hour * 60 + b.time!.minute;
    return at.compareTo(bt);
  }

  void _openDetail(Deadline d) {
    Navigator.of(
      context,
    ).push(SlideFadeRoute<void>(builder: (_) => DeadlineDetailView(id: d.id)));
  }

  Future<void> _confirmDelete(Deadline d) async {
    final ok = await confirmDeleteDeadline(context);
    if (ok == true) {
      _store.remove(d);
      HapticFeedback.mediumImpact();
      if (mounted) {
        showUndoSnack(
          context,
          message: tr('deadline_deleted'),
          onUndo: () => _store.restore(d),
        );
      }
    }
  }

  void _toggle(Deadline d) {
    HapticFeedback.selectionClick();
    _store.toggleDone(d);
  }

  int _countFor(List<Deadline> pending, String? c) =>
      pending.where((d) => c == null || d.category == c).length;

  // ---- build ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final hp = media.size.width < 360 ? 12.0 : 18.0;

    final all = _store.items;
    final myCategories = _store.categories;
    // A filter whose last deadline was deleted or renamed falls back to All.
    if (_filter != null && !myCategories.contains(_filter)) _filter = null;
    final pendingAll = all.where((d) => !d.done).toList();
    final filtered = _filter == null
        ? all
        : all.where((d) => d.category == _filter).toList();

    final listBottom = 18 + kNavBarSpace + media.viewPadding.bottom;

    return Scaffold(
      backgroundColor: _background,
      body: HeaderCollapse(
        child: Stack(
          children: [
            // ── Content: scrolls UNDER the blurred header ─────────────────────
            Positioned.fill(
              child: all.isEmpty
                  ? Padding(
                      padding: EdgeInsets.only(top: _headerHeight),
                      child: _EmptyDeadline(
                        onAdd: () => DeadlineSheet.open(context),
                      ),
                    )
                  : ListView(
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        hp,
                        // Chips sit right above the first section: a small gap
                        // instead of the full page gap.
                        _headerHeight +
                            (myCategories.isNotEmpty ? 16 : kHeaderGap),
                        hp,
                        listBottom,
                      ),
                      children: _buildListChildren(filtered),
                    ),
            ),

            // ── Header ────────────────────────────────────────────────────────
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: CollapsibleHeader(
                child: MeasureSize(
                  onChange: (size) {
                    if (!mounted) return;
                    if ((size.height - _headerHeight).abs() > 0.5) {
                      setState(() => _headerHeight = size.height);
                    }
                  },
                  child: BlurHeader(
                    child: SafeArea(
                      bottom: false,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Padding(
                            padding: EdgeInsets.fromLTRB(hp, 12, hp, 0),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tr('deadline'),
                                        style: TextStyle(
                                          fontFamily: 'inter',
                                          fontFamilyFallback: const [
                                            'Vazirmatn',
                                          ],
                                          fontSize: 28,
                                          fontWeight: FontWeight.bold,
                                          color: _primary,
                                          letterSpacing: -0.8,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        pendingAll.isEmpty
                                            ? tr('none_pending')
                                            : trp('n_pending', {
                                                'n': pendingAll.length,
                                              }),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: _secondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Filter by the categories the user made (hidden until
                          // the user has made at least one).
                          if (myCategories.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: SizedBox(
                                height: 38,
                                child: ListView(
                                  scrollDirection: Axis.horizontal,
                                  physics: const BouncingScrollPhysics(),
                                  padding: EdgeInsets.symmetric(horizontal: hp),
                                  children: [
                                    _chipFor(null, tr('all'), pendingAll),
                                    for (final c in myCategories) ...[
                                      const SizedBox(width: 8),
                                      _chipFor(c, c, pendingAll),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chipFor(String? c, String label, List<Deadline> pending) {
    return _FilterChip(
      label: label,
      count: _countFor(pending, c),
      selected: _filter == c,
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _filter = c);
      },
    );
  }

  List<Widget> _buildListChildren(List<Deadline> items) {
    final today = Jalali.now();
    final thisMonth = _monthIndex(today);

    final pending = items.where((d) => !d.done).toList()..sort(_compare);
    final completed = items.where((d) => d.done).toList()
      ..sort((a, b) => _compare(b, a));

    final overdue = <Deadline>[];
    final urgent = <Deadline>[];
    final rest = <Deadline>[];
    final next = <Deadline>[];
    final later = <Deadline>[];

    for (final d in pending) {
      final days = daysBetween(today, d.date);
      if (days < 0) {
        overdue.add(d);
      } else if (days <= 7) {
        urgent.add(d);
      } else if (_monthIndex(d.date) <= thisMonth) {
        rest.add(d);
      } else if (_monthIndex(d.date) == thisMonth + 1) {
        next.add(d);
      } else {
        later.add(d);
      }
    }

    final sections = <(String, List<Deadline>, bool)>[
      (tr('sec_overdue'), overdue, true),
      (tr('sec_urgent'), urgent, false),
      (tr('sec_upcoming'), rest, false),
      (tr('sec_next_month'), next, false),
      (tr('sec_later'), later, false),
    ];

    final children = <Widget>[];

    for (final s in sections) {
      if (s.$2.isEmpty) continue;
      children.add(_SectionHeader(title: s.$1, count: s.$2.length, red: s.$3));
      for (final d in s.$2) {
        children.add(_cardFor(d, today));
      }
      children.add(const SizedBox(height: 8));
    }

    if (pending.isEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 26),
          child: Column(
            children: [
              if (_filter == null && completed.isNotEmpty) ...[
                LivaIconView(LivaIcons.checkCircle, color: P.text, size: 32),
                const SizedBox(height: 10),
              ],
              Text(
                _filter == null
                    ? tr('all_deadlines_done')
                    : trp('none_in_dl_cat', {'c': _filter!}),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _secondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (completed.isNotEmpty) {
      children.add(const SizedBox(height: 6));
      children.add(
        _CompletedHeader(
          expanded: _showCompleted,
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _showCompleted = !_showCompleted);
          },
        ),
      );
      children.add(
        AnimatedSize(
          duration: Fx.d(220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _showCompleted
              ? Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Column(
                    children: [for (final d in completed) _cardFor(d, today)],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      );
    }

    return children;
  }

  Widget _cardFor(Deadline d, Jalali today) {
    return _DeadlineCard(
      key: ValueKey(d.id),
      deadline: d,
      days: daysBetween(today, d.date),
      onTap: () => _openDetail(d),
      onToggle: () => _toggle(d),
      onDelete: () => _confirmDelete(d),
    );
  }
}

// ---------------------------------------------------------------------------
// Delete confirmation (shared by the list and the details page)
// ---------------------------------------------------------------------------

Future<bool?> confirmDeleteDeadline(BuildContext context) => confirmDelete(
  context,
  title: tr('delete_deadline'),
  body: tr('delete_deadline_body'),
);

// ---------------------------------------------------------------------------
// List widgets
// ---------------------------------------------------------------------------

class _FilterChip extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: Fx.d(180),
        curve: Curves.easeOutCubic,
        height: 38,
        decoration: BoxDecoration(
          color: selected ? P.text : _card,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: selected ? P.onAccent : _primary,
                    ),
                  ),
                  if (count > 0) ...[
                    const SizedBox(width: 6),
                    Text(
                      '$count',
                      style: TextStyle(
                        fontFamily: 'inter',
                        fontFamilyFallback: const ['Vazirmatn'],
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? P.onAccent.withValues(alpha: 0.6)
                            : _muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final int count;
  final bool red;

  const _SectionHeader({
    required this.title,
    required this.count,
    required this.red,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 12),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: red ? _red : _primary,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            faDigits('$count'),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _DeadlineCard extends StatelessWidget {
  final Deadline deadline;
  final int days;
  final VoidCallback onTap;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  const _DeadlineCard({
    super.key,
    required this.deadline,
    required this.days,
    required this.onTap,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final d = deadline;
    final done = d.done;
    final urgent = !done && days <= 3;
    final stripe = urgencyColor(days);
    final timeText = d.time == null ? '' : ' · ${fmtTime24(d.time!)}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PressScale(
        scale: 0.985,
        child: SwipeTile(
          id: d.id,
          radius: 24,
          done: done,
          onDelete: onDelete,
          onToggle: onToggle,
          child: Material(
            color: _card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: _border),
            ),
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 4,
                          height: 24,
                          decoration: BoxDecoration(
                            color: done ? _muted : stripe,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 10),
                        GestureDetector(
                          onTap: onToggle,
                          behavior: HitTestBehavior.opaque,
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: AnimatedContainer(
                              duration: Fx.d(180),
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                color: done ? P.text : Colors.transparent,
                                border: Border.all(
                                  color: done ? P.text : P.textSec,
                                  width: 1.8,
                                ),
                              ),
                              child: popCheck(
                                done,
                                LivaIconView(
                                  LivaIcons.check,
                                  color: P.onAccent,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            d.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: done ? P.textSec : _primary,
                            ),
                          ),
                        ),
                        if (d.repeat != DeadlineRepeat.none) ...[
                          const SizedBox(width: 8),
                          LivaIconView(
                            LivaIcons.repeat,
                            size: 17,
                            color: _muted,
                          ),
                        ],
                        const SizedBox(width: 8),
                        if (d.category.isNotEmpty)
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 90),
                            child: Text(
                              d.category,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: _muted),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 15,
                      ),
                      decoration: BoxDecoration(
                        color: urgent ? _red.withValues(alpha: 0.12) : _chip,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          LivaIconView(
                            LivaIcons.calendar,
                            size: 22,
                            color: urgent ? _red : _primary,
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              '${daysText(days)}$timeText',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w500,
                                color: urgent ? _red : _primary,
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (d.amount != null)
                            Text(
                              formatAmount(d.amount!),
                              style: TextStyle(fontSize: 14.5, color: _primary),
                            ),
                        ],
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

class _CompletedHeader extends StatelessWidget {
  final bool expanded;
  final VoidCallback onTap;

  const _CompletedHeader({required this.expanded, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                tr('completed'),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: _primary,
                ),
              ),
            ),
            AnimatedRotation(
              turns: expanded ? 0 : -0.25,
              duration: Fx.d(180),
              child: LivaIconView(
                LivaIcons.chevronDown,
                color: _secondary,
                size: 24,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The centered white "Add Deadline" button (opens the add menu).
class _EmptyDeadline extends StatelessWidget {
  final VoidCallback onAdd;

  const _EmptyDeadline({required this.onAdd});

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: LivaIcons.hourglass,
    title: tr('empty_deadline_title'),
    subtitle: tr('empty_deadline_sub'),
    actionLabel: tr('new_deadline'),
    onAction: onAdd,
  );
}

// ---------------------------------------------------------------------------
// Details page (read-only info, laid out like the New deadline form)
// ---------------------------------------------------------------------------

class DeadlineDetailView extends StatelessWidget {
  final String id;

  const DeadlineDetailView({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    final store = DeadlineStore.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([store, AppSettings.instance]),
      builder: (context, _) {
        final d = store.byId(id);

        // Deleted: show an empty page while the route is popping.
        if (d == null) return Scaffold(backgroundColor: _background);

        final days = daysBetween(Jalali.now(), d.date);
        final urgent = !d.done && days <= 3;

        return DetailScaffold(
          title: tr('deadline_details'),
          actions: DetailActions(
            primaryLabel: d.done ? tr('mark_undone') : tr('mark_done'),
            onPrimary: () {
              HapticFeedback.selectionClick();
              store.toggleDone(d);
            },
            editLabel: tr('edit'),
            onEdit: () => DeadlineSheet.open(context, deadline: d),
            deleteLabel: tr('delete'),
            onDelete: () async {
              final ok = await confirmDeleteDeadline(context);
              if (ok == true && context.mounted) {
                store.remove(d);
                HapticFeedback.mediumImpact();
                showUndoSnack(
                  context,
                  message: tr('deadline_deleted'),
                  onUndo: () => store.restore(d),
                );
                Navigator.pop(context);
              }
            },
          ),
          children: [
            DetailSummary(
              icon: LivaIcons.event,
              title: d.title,
              headline: d.done ? tr('completed') : daysText(days),
              urgent: urgent,
            ),
            const SizedBox(height: 22),
            DetailSectionLabel(tr('deadline_info')),
            InfoGroup(
              items: [
                if (d.category.isNotEmpty) InfoItem(tr('category'), d.category),
                InfoItem(tr('due_date'), fmtJalali(d.date)),
                InfoItem(
                  tr('time'),
                  d.time == null ? tr('not_set') : fmtTime24(d.time!),
                  dim: d.time == null,
                ),
                InfoItem(
                  tr('amount'),
                  d.amount == null
                      ? tr('not_recorded')
                      : formatAmount(d.amount!),
                  dim: d.amount == null,
                ),
                InfoItem(
                  tr('alarm'),
                  d.alert.label,
                  dim: d.alert == DeadlineAlert.none,
                ),
                InfoItem(
                  tr('repeat'),
                  d.repeat.label,
                  dim: d.repeat == DeadlineRepeat.none,
                ),
              ],
            ),
            const SizedBox(height: 22),
            DetailSectionLabel(tr('description')),
            DetailNote(
              text: d.note.isEmpty ? tr('no_description') : d.note,
              empty: d.note.isEmpty,
            ),
          ],
        );
      },
    );
  }
}
