
import 'package:material_ui/material_ui.dart';
import '../../core/settings/app_settings.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'package:shamsi_date/shamsi_date.dart';

import '../../Routes/routes.dart';
import '../../Routes/ios_sheet.dart';
import '../../core/l10n/strings.dart';
import '../../core/navigation/page_actions.dart';
import '../../widgets/glass_panel.dart';
import '../calender/calendar_view.dart';
import '../daily/add_page.dart';
import '../../core/theme/palette.dart';

abstract final class _C {
  static Color get background => P.bgDeep;
  static Color get active => P.text;
  // Dimmed color for unselected rows so the selected one stands out clearly.
  static Color get inactive => P.textSec;

  static Color get glassSelected => P.ov(0.15); // white @ ~15%

  // Sliding indicator on the main bar (soft gray pill like the reference).
  static Color get navIndicator => P.ov(0.08); // white @ ~8%

  // Change the font in ONE place (family name from pubspec.yaml).
  static const fontFamily = 'inter';
}

class _NavItem {
  final String labelKey;
  final IconData icon;
  final String route;

  const _NavItem({
    required this.labelKey,
    required this.icon,
    required this.route,
  });
}

class Navigationbarview extends StatefulWidget {
  static const String routeName = '/navigationbarview';

  const Navigationbarview({super.key});

  @override
  State<Navigationbarview> createState() => _NavigationbarviewState();
}

class _NavigationbarviewState extends State<Navigationbarview>
    with TickerProviderStateMixin {
  // ---- Layout constants -------------------------------------------------
  static const double _barHeight = 52;
  static const double _rowExtent = 48; // 46 row + 2 vertical padding
  static const double _menuVerticalPadding = 10; // 5 top + 5 bottom

  // Distance (px) the finger must travel for a full open/close.
  late final double _dragRange =
      (_allItems.length * _rowExtent + _menuVerticalPadding) - _barHeight;

  // ---- Animation --------------------------------------------------------
  late final AnimationController _controller;

  /// Plays when the page changes: the new page fades and slides in softly.
  late final AnimationController _pageCtrl;
  double _pageDir = 1;

  // Critically damped (ratio 1): no overshoot. The controller clamps to 0..1,
  // so an underdamped spring would hit the end with speed and stop abruptly.
  // Closing is a little softer than opening.
  static final _openSpring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 480,
    ratio: 1,
  );
  static final _closeSpring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 400,
    ratio: 1,
  );

  // ---- iOS-style sheet effect ------------------------------------------
  // 0 = sheet closed, 1 = sheet fully open. Drives the page-behind scale.
  // Same curve for the sheet and the page behind it, so they stay in sync.

  bool _isExpanded = false;
  bool _isDragging = false;
  bool _passedHalf = false;

  double _dragStartValue = 0;
  double _dragStartY = 0;

  int _selectedIndex = 0;

  // Pages are built lazily and kept alive (IndexedStack) so switching tabs
  // does not reset scroll position / state.
  final Map<String, Widget> _pages = {};
  final Set<int> _visited = {0};

  final List<_NavItem> _mainItems = const [
    _NavItem(
      labelKey: 'nav_dashboard',
      icon: Symbols.space_dashboard_rounded,
      route: '/Dashbord',
    ),
    _NavItem(labelKey: 'nav_daily', icon: Symbols.task_alt_rounded, route: '/Daily'),
    _NavItem(labelKey: 'nav_finance', icon: Symbols.wallet_rounded, route: '/Money'),
  ];

  late final List<_NavItem> _allItems = [
    ..._mainItems,
    const _NavItem(
      labelKey: 'nav_calendar',
      icon: Symbols.calendar_month_rounded,
      route: '/Calendar',
    ),
    const _NavItem(
      labelKey: 'nav_shopping',
      icon: Symbols.receipt_long_rounded,
      route: '/Shopping',
    ),
    const _NavItem(
      labelKey: 'nav_deadline',
      icon: Symbols.hourglass_top_rounded,
      route: '/Deadline',
    ),
    const _NavItem(
      labelKey: 'nav_settings',
      icon: Symbols.settings_rounded,
      route: '/settings',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
    _pageCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      value: 1,
    );
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    _controller.dispose();
    super.dispose();
  }

  // ---- Open / close with spring ----------------------------------------

  void _settle(bool expand, {double pixelVelocity = 0}) {
    // pixelVelocity: px/s, negative = finger moving up.
    // Convert to controller units per second (positive = opening).
    final velocity = -pixelVelocity / _dragRange;

    if (mounted) {
      setState(() => _isExpanded = expand);
    }

    final simulation = SpringSimulation(
      expand ? _openSpring : _closeSpring,
      _controller.value,
      expand ? 1.0 : 0.0,
      velocity,
      snapToEnd: true,
    );

    _controller.animateWith(simulation);
  }

  void _toggleMenu() {
    HapticFeedback.selectionClick();
    _settle(!_isExpanded);
  }

  void _dismissMenu() {
    if (!_isExpanded && _controller.value == 0) return;
    _settle(false);
  }

  // ---- Drag -------------------------------------------------------------

  void _handleDragStart(DragStartDetails details) {
    _controller.stop();
    _dragStartValue = _controller.value;
    _dragStartY = details.globalPosition.dy;
    _isDragging = true;
    _passedHalf = _controller.value > 0.5;
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (!_isDragging) return;

    final distance = _dragStartY - details.globalPosition.dy;
    final raw = _dragStartValue + distance / _dragRange;

    final next = raw.clamp(0.0, 1.0).toDouble();
    _controller.value = next;

    final expanded = next > 0.02;
    if (_isExpanded != expanded) {
      setState(() => _isExpanded = expanded);
    }

    final half = next > 0.5;
    if (half != _passedHalf) {
      _passedHalf = half;
      HapticFeedback.selectionClick();
    }
  }

  void _handleDragEnd(DragEndDetails details) {
    if (!_isDragging) return;
    _isDragging = false;

    final velocity = details.primaryVelocity ?? 0;

    final projected = _controller.value + (-velocity / _dragRange) * 0.12;
    final shouldExpand = velocity.abs() > 300 ? velocity < 0 : projected >= 0.5;

    _settle(shouldExpand, pixelVelocity: velocity);
  }

  void _handleDragCancel() {
    if (!_isDragging) return;
    _isDragging = false;
    _settle(_controller.value >= 0.5);
  }

  // ---- Selection --------------------------------------------------------

  void _selectItem(int index) {
    if (index < 0 || index >= _allItems.length) return;

    final item = _allItems[index];

    HapticFeedback.selectionClick();

    if (routes[item.route] == null) return;

    if (index != _selectedIndex) {
      // Moving to a later tab: the page enters from the end side.
      _pageDir = (index > _selectedIndex ? 1.0 : -1.0) *
          (AppSettings.instance.isFa ? -1.0 : 1.0);
      _pageCtrl.forward(from: 0);
    }

    setState(() {
      _selectedIndex = index;
      _visited.add(index);
    });

    if (_isExpanded) {
      // Short pause so the new selection is seen before the menu closes.
      Future.delayed(const Duration(milliseconds: 130), () {
        if (mounted && !_isDragging) _settle(false);
      });
    } else {
      _settle(false);
    }
  }

  Widget _pageFor(String route) {
    final cached = _pages[route];
    if (cached != null) return cached;

    final builder = routes[route];

    if (builder == null) {
      return Scaffold(
        backgroundColor: _C.background,
        body: SizedBox.expand(),
      );
    }

    final page = Builder(builder: builder);
    _pages[route] = page;

    return page;
  }

  // ---- "+" button: opens the add menu of the page you are on ------------

  void _onCreate() {
    final route = _allItems[_selectedIndex].route;
    final action = PageActions.of(route);

    if (action != null) {
      HapticFeedback.lightImpact();
      _dismissMenu();
      action();
    } else if (route != '/settings') {
      _openAddPage(); // Dashboard, Daily, Calendar → "New Page"
    }
  }

  // ---- Add page (iOS-style sheet) --------------------------------------

  Future<void> _openAddPage() async {
    HapticFeedback.lightImpact();
    _dismissMenu();

    await showIosSheet<void>(
      context,
      AddPage(
        date: _allItems[_selectedIndex].route == '/Dashbord'
            ? Jalali.now()
            : CalendarView.sharedSelectedDate.value,
      ),
    );
  }

  // ---- Build ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _selectedIndex == 0 && !_isExpanded,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;

        if (_isExpanded) {
          _dismissMenu();
        } else {
          _selectItem(0);
        }
      },
      child: Scaffold(
        // Black behind the scaled-down page, like iOS.
        backgroundColor: const Color(0xFF000000),
        body: ValueListenableBuilder<double>(
          valueListenable: iosSheetProgress,
          child: _buildContent(),
          builder: (context, t, child) {
            final topInset = MediaQuery.paddingOf(context).top;
            return Transform.translate(
              offset: Offset(0, topInset * 0.5 * t),
              child: Transform.scale(
                scale: 1 - 0.08 * t,
                alignment: Alignment.topCenter,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(36 * t),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      child!,
                      // Page behind gets a little darker.
                      IgnorePointer(
                        child: ColoredBox(
                          color: Colors.black.withValues(alpha: 0.35 * t),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildContent() {
    return ColoredBox(
      color: _C.background,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _pageCtrl,
              builder: (context, child) {
                final t = Curves.easeOutCubic.transform(_pageCtrl.value);
                if (t >= 1) return child!;
                return Opacity(
                  opacity: Curves.easeOut.transform(
                    (_pageCtrl.value / 0.7).clamp(0.0, 1.0),
                  ),
                  child: Transform.translate(
                    offset: Offset(_pageDir * 28 * (1 - t), 0),
                    child: child,
                  ),
                );
              },
              child: IndexedStack(
                index: _selectedIndex,
                children: [
                  for (int i = 0; i < _allItems.length; i++)
                    _visited.contains(i)
                        ? _pageFor(_allItems[i].route)
                        : const SizedBox.shrink(),
                ],
              ),
            ),
          ),
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                final t = _controller.value;
                return IgnorePointer(
                  ignoring: t < 0.01,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _dismissMenu,
                    child: ColoredBox(
                      color: Colors.black.withValues(alpha: 0.45 * t),
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned(
            left: 8,
            right: 8,
            bottom: 8,
            child: SafeArea(top: false, child: _buildNavigation()),
          ),
        ],
      ),
    );
  }

  Widget _buildNavigation() {
    final showCreate = _allItems[_selectedIndex].route != '/settings';

    // The "+" button (52) and its gap (10) take 62px. Without the button
    // (Settings) the same width is split on both sides, so the bar keeps its
    // size and sits exactly in the middle of the screen.
    const double sideWhenHidden = 31;

    final bar = Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onVerticalDragStart: _handleDragStart,
        onVerticalDragUpdate: _handleDragUpdate,
        onVerticalDragEnd: _handleDragEnd,
        onVerticalDragCancel: _handleDragCancel,
        child: GlassPanel(
          radius: 30,
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final t = _controller.value;

                // The bar fades out early while opening and only
                // comes back once the menu is mostly gone, so the two
                // never overlap. Rows fade/slide with a stagger.
                final barOpacity = Curves.easeIn.transform(
                  ((0.5 - t) / 0.4).clamp(0.0, 1.0),
                );

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRect(
                      child: Align(
                        alignment: Alignment.topCenter,
                        heightFactor: t,
                        child: _buildExpandedMenu(t),
                      ),
                    ),
                    ClipRect(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        heightFactor: 1 - t,
                        child: IgnorePointer(
                          ignoring: t > 0.3,
                          child: Opacity(
                            opacity: barOpacity,
                            child: _buildMainBar(),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: showCreate ? 0 : sideWhenHidden,
              height: _barHeight,
            ),
            bar,
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: showCreate ? 62 : sideWhenHidden,
              height: _barHeight,
              alignment: AlignmentDirectional.centerEnd,
              child: showCreate
                  ? Padding(
                      padding: const EdgeInsetsDirectional.only(start: 10),
                      child: _CreateButton(visible: true, onTap: _onCreate),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainBar() {
    final slotCount = _mainItems.length + 1; // 3 tabs + more/split slot
    final indicatorSlot = _selectedIndex.clamp(0, slotCount - 1);

    return SizedBox(
      height: _barHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final slotWidth = constraints.maxWidth / slotCount;

          return Stack(
            children: [
              // Sliding active pill, snug against the bar edges.
              // Directional: in Persian (RTL) the tabs run right to left, so the
              // pill must be measured from the start edge, not from the left.
              AnimatedPositionedDirectional(
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeOutQuart,
                start: indicatorSlot * slotWidth,
                top: 0,
                width: slotWidth,
                height: _barHeight,
                child: Padding(
                  padding: const EdgeInsets.all(1),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: _C.navIndicator,
                      borderRadius: BorderRadius.circular(_barHeight),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (int index = 0; index < _mainItems.length; index++)
                    SizedBox(
                      width: slotWidth,
                      height: _barHeight,
                      child: _MainTab(
                        item: _mainItems[index],
                        selected: _selectedIndex == index,
                        onTap: () => _selectItem(index),
                      ),
                    ),
                  SizedBox(
                    width: slotWidth,
                    height: _barHeight,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(
                          scale: Tween<double>(
                            begin: 0.8,
                            end: 1,
                          ).animate(animation),
                          child: child,
                        ),
                      ),
                      child: _selectedIndex >= _mainItems.length
                          ? _SplitButton(
                              key: ValueKey('split_$_selectedIndex'),
                              item: _allItems[_selectedIndex],
                              onSelect: _toggleMenu,
                            )
                          : _MoreButton(
                              key: const ValueKey('more'),
                              expanded: _isExpanded,
                              onTap: _toggleMenu,
                            ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildExpandedMenu(double t) {
    const rowDelay = 0.035; // stagger between rows
    const rowSpan = 0.45; // how much of `t` one row takes to appear

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 5, 4, 5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int index = 0; index < _allItems.length; index++)
            Builder(
              builder: (context) {
                // Top rows appear first when opening; the bottom rows
                // disappear first when closing (same curve, reversed t).
                final p = Curves.easeOutCubic.transform(
                  ((t - index * rowDelay) / rowSpan).clamp(0.0, 1.0),
                );
                return Opacity(
                  opacity: p,
                  child: Transform.translate(
                    offset: Offset(0, (1 - p) * 10),
                    child: _ListRow(
                      item: _allItems[index],
                      selected: _selectedIndex == index,
                      onTap: () => _selectItem(index),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _MainTab extends StatelessWidget {
  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  const _MainTab({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(30),
            // No tap flash: only the sliding indicator shows the selection.
            splashFactory: NoSplash.splashFactory,
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            hoverColor: Colors.transparent,
            focusColor: Colors.transparent,
            child: const SizedBox.expand(),
          ),
        ),
        IgnorePointer(
          child: Center(
            child: AnimatedScale(
              scale: selected ? 1.06 : 1,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              child: Icon(
                item.icon,
                size: 27,
                weight: 700,
                fill: selected ? 1 : 0,
                color: _C.active,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MoreButton extends StatelessWidget {
  final bool expanded;
  final VoidCallback onTap;

  const _MoreButton({super.key, required this.expanded, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: expanded ? tr('nav_close_menu') : tr('nav_more'),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(30),
          onTap: onTap,
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                return FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(scale: animation, child: child),
                );
              },
              child: Icon(
                expanded
                    ? Symbols.keyboard_arrow_up_rounded
                    : Symbols.unfold_more_rounded,
                key: ValueKey(expanded),
                color: _C.active,
                size: 25,
                weight: 700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SplitButton extends StatelessWidget {
  final _NavItem item;
  final VoidCallback onSelect;

  const _SplitButton({super.key, required this.item, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onSelect,
        child: Center(
          child: Icon(
            item.icon,
            color: _C.active,
            size: 27,
            weight: 700,
            fill: 1,
          ),
        ),
      ),
    );
  }
}

/// A single row of the expanded menu.
/// Same language as the bar: a plain icon (no inner tile), a pill-shaped
/// glass fill for the selected row, bright icon + text when selected and
/// dimmed otherwise.
class _ListRow extends StatelessWidget {
  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  const _ListRow({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? _C.active : _C.inactive;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        height: 46,
        decoration: BoxDecoration(
          color: selected ? _C.glassSelected : Colors.transparent,
          borderRadius: BorderRadius.circular(23),
        ),
        // Material + InkWell ABOVE the colored container so the ripple
        // is visible on top of the selected fill.
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(23),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 18, 0),
              child: Row(
                children: [
                  Icon(
                    item.icon,
                    size: 24,
                    weight: selected ? 700 : 500,
                    fill: selected ? 1 : 0,
                    color: color,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 200),
                      style: TextStyle(
                        fontFamily: _C.fontFamily,
                        color: color,
                        fontSize: 15.5,
                        height: 1.2,
                        letterSpacing: -0.2,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                      child: Text(
                        tr(item.labelKey),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CreateButton extends StatelessWidget {
  final bool visible;
  final VoidCallback onTap;

  const _CreateButton({required this.visible, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedScale(
        scale: visible ? 1 : 0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutBack,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: const Duration(milliseconds: 160),
          child: Semantics(
            button: true,
            label: tr('nav_create'),
            child: Tooltip(
              message: tr('nav_create'),
              child: SizedBox(
                width: 52,
                height: 52,
                child: GlassPanel(
                  radius: 26,
                  child: Material(
                    color: Colors.transparent,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onTap,
                      child: Center(
                        child: Icon(
                          Symbols.add_rounded,
                          color: _C.active,
                          size: 29,
                          weight: 700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
