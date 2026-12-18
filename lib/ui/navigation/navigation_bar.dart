import 'package:material_ui/material_ui.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../core/calendar/liva_calendar.dart';

import '../../routes/routes.dart';
import '../../routes/ios_sheet.dart';
import '../../core/l10n/strings.dart';
import '../../core/navigation/page_actions.dart';
import '../../widgets/liva_icons.dart';
import '../calendar/calendar_view.dart';
import '../daily/add_page.dart';
import '../../core/settings/fx.dart';
import '../../widgets/glass_filter.dart';
import '../../core/theme/palette.dart';

abstract final class _C {
  static Color get background => P.bgDeep;

  // Linear uses ONE foreground colour for every icon and label (selected or
  // not). Only the pill tells you where you are.
  static Color get active => P.text;

  // Glass surface: page colour + 6 % white (≈ #181818 in dark), 72 % opaque
  // so the blurred page shows through like Linear's expanded menu.
  // Light mode needs a denser glass: text and coloured bars behind it would
  // otherwise smudge the bar and the menu.
  static Color get surface => Color.alphaBlend(
    P.ov(P.light ? 0.035 : 0.06),
    P.bgDeep,
  ).withValues(alpha: P.light ? 0.90 : 0.80);
  static Color get hairline => P.ov(0.08);

  // Glass off: the same tint, fully opaque, no blur.
  static Color get solidSurface =>
      Color.alphaBlend(P.ov(P.light ? 0.03 : 0.06), P.bgDeep);

  // Soft 3D: light comes from above. A thin bright rim on the top edge, a
  // faint shade on the bottom edge, and a soft shadow under the glass.
  static Color get rimTop => P.light
      ? Colors.white.withValues(alpha: 0.95)
      : Colors.white.withValues(alpha: 0.30);
  static Color get rimBottom => P.light
      ? Colors.black.withValues(alpha: 0.10)
      : Colors.black.withValues(alpha: 0.35);
  static Color get glazeTop =>
      P.light ? Colors.white.withValues(alpha: 0.0) : Colors.white.withValues(alpha: 0.05);
  static Color get glazeBottom =>
      Colors.black.withValues(alpha: P.light ? 0.02 : 0.12);
  static Color get dropShadow =>
      Colors.black.withValues(alpha: P.light ? 0.08 : 0.30);

  /// The active tab / selected menu row: a flat, calm pill.
  /// Light mode = soft grey (never white), dark mode = faint white veil.
  /// No blurred shadow: cheap to paint, so the jelly animation stays smooth
  /// on old phones.
  static BoxDecoration raisedPill(double height) => BoxDecoration(
        borderRadius: BorderRadius.circular(height),
        color: P.light ? const Color(0xFFDFDFE6) : P.ov(0.11),
        border: Border.all(
          color: P.light ? P.ov(0.06) : Colors.white.withValues(alpha: 0.06),
          width: 0.8,
        ),
      );

  // Change the font in ONE place (family name from pubspec.yaml).
  static const fontFamily = 'inter';
}

class _NavItem {
  final String labelKey;
  final LivaIcon icon;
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
  // Measured from the Linear recordings (dp):
  // bar 56 = 48 inner + 4 padding on each side · 4 slots of 64 · "+" 56 · gap 12
  static const double _barHeight = 48; // inner height of the bar row
  static const double _barPadding = 4;
  static const double _barOuterHeight = _barHeight + _barPadding * 2; // 56
  static const double _createSize = 56;
  static const double _createGap = 12;
  static const double _maxWidth = 4 * 64 + _barPadding * 2 + _createSize + _createGap; // 332
  static const double _rowExtent = 50; // 46 pill + 2 + 2
  static const double _menuVerticalPadding = 8; // 4 top + 4 bottom

  // Distance (px) the finger must travel for a full open/close.
  late final double _dragRange =
      (_allItems.length * _rowExtent + _menuVerticalPadding) - _barHeight;

  // ---- Animation --------------------------------------------------------
  late final AnimationController _controller;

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
      icon: LivaIcons.dashboard,
      route: '/Dashboard',
    ),
    _NavItem(labelKey: 'nav_daily', icon: LivaIcons.daily, route: '/Daily'),
    _NavItem(labelKey: 'nav_finance', icon: LivaIcons.finance, route: '/Money'),
  ];

  late final List<_NavItem> _allItems = [
    ..._mainItems,
    const _NavItem(
      labelKey: 'nav_calendar',
      icon: LivaIcons.calendar,
      route: '/Calendar',
    ),
    const _NavItem(
      labelKey: 'nav_shopping',
      icon: LivaIcons.shopping,
      route: '/Shopping',
    ),
    const _NavItem(
      labelKey: 'nav_deadline',
      icon: LivaIcons.deadline,
      route: '/Deadline',
    ),
    const _NavItem(
      labelKey: 'nav_settings',
      icon: LivaIcons.settings,
      route: '/settings',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);

  }

  @override
  void dispose() {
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

    // Spring off: a plain, short ease-out slide.
    if (!Fx.nav) {
      _controller.animateTo(
        expand ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
      );
      return;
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

  Future<void> _openAddPage({Jalali? date}) async {
    HapticFeedback.lightImpact();
    _dismissMenu();

    await showIosSheet<void>(
      context,
      AddPage(
        date: date ??
            (_allItems[_selectedIndex].route == '/Dashboard'
                ? Jalali.now()
                : CalendarView.sharedSelectedDate.value),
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
            final radius = 36 * t;
            return Transform.translate(
              offset: Offset(0, topInset * 0.5 * t),
              child: Transform.scale(
                scale: 1 - 0.08 * t,
                alignment: Alignment.topCenter,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(radius),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          // The page is drawn once into its own layer; the
                          // shrinking only transforms that layer, so heavy
                          // pages (Money, Deadlines) stay smooth.
                          RepaintBoundary(child: child!),
                          // Page behind gets a little darker.
                          IgnorePointer(
                            child: ColoredBox(
                              color: Colors.black.withValues(alpha: 0.35 * t),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Always-round corners, whatever the page contains.
                    SheetCornerMask(
                      radius: radius,
                      color: const Color(0xFF000000),
                    ),
                  ],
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
                      color: Colors.transparent,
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

    // The "+" button and its gap take this much. Without the button
    // (Settings) the same width is split on both sides, so the bar keeps its
    // size and sits exactly in the middle of the screen.
    const double createSlot = _createSize + _createGap;
    const double sideWhenHidden = createSlot / 2;

    final bar = Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onVerticalDragStart: _handleDragStart,
        onVerticalDragUpdate: _handleDragUpdate,
        onVerticalDragEnd: _handleDragEnd,
        onVerticalDragCancel: _handleDragCancel,
        child: _LinearGlass(
          radius: _barOuterHeight / 2,
          child: Padding(
            padding: const EdgeInsets.all(_barPadding),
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
        constraints: const BoxConstraints(maxWidth: _maxWidth),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            AnimatedContainer(
              duration: Fx.d(220),
              curve: Curves.easeOutCubic,
              width: showCreate ? 0 : sideWhenHidden,
              height: _barOuterHeight,
            ),
            bar,
            AnimatedContainer(
              duration: Fx.d(220),
              curve: Curves.easeOutCubic,
              width: showCreate ? createSlot : sideWhenHidden,
              height: _barOuterHeight,
              alignment: AlignmentDirectional.centerEnd,
              child: showCreate
                  ? Padding(
                      padding: const EdgeInsetsDirectional.only(start: _createGap),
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
              // Jelly pill: sticks to the old tab, stretches, then snaps onto
              // the new one. Directional: in Persian (RTL) the tabs run right
              // to left, so it is measured from the start edge.
              _JellyPill(
                index: indicatorSlot,
                slotWidth: slotWidth,
                height: _barHeight,
                decoration: _C.raisedPill(_barHeight),
              ),
              Row(
                children: [
                  for (int index = 0; index < _mainItems.length; index++)
                    SizedBox(
                      width: slotWidth,
                      height: _barHeight,
                      child: _MainTab(
                        item: _mainItems[index],
                        onTap: () => _selectItem(index),
                      ),
                    ),
                  SizedBox(
                    width: slotWidth,
                    height: _barHeight,
                    child: AnimatedSwitcher(
                      duration: Fx.d(220),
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
    final rowDelay = Fx.nav ? 0.035 : 0.0; // stagger between rows
    const rowSpan = 0.45; // how much of `t` one row takes to appear

    return Padding(
      // Horizontal inset: the selected pill floats inside the glass with
      // breathing room on both sides, like Linear.
      padding: const EdgeInsets.symmetric(
        vertical: _menuVerticalPadding / 2,
        horizontal: 6,
      ),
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

/// The sliding pill of the closed bar. Both edges move with different timing:
/// the leading edge runs ahead, the trailing edge follows a moment later, so
/// the pill stretches and then contracts (iOS "jelly"). Only one positioned
/// box is animated: no blur, no shader, no layout of the tabs themselves.
class _JellyPill extends StatefulWidget {
  final int index;
  final double slotWidth;
  final double height;
  final BoxDecoration decoration;

  const _JellyPill({
    required this.index,
    required this.slotWidth,
    required this.height,
    required this.decoration,
  });

  @override
  State<_JellyPill> createState() => _JellyPillState();
}

class _JellyPillState extends State<_JellyPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
  );
  late final Animation<double> _lead = CurvedAnimation(
    parent: _c,
    curve: const Interval(0.0, 0.7, curve: Curves.easeOutCubic),
  );
  late final Animation<double> _trail = CurvedAnimation(
    parent: _c,
    curve: const Interval(0.18, 1.0, curve: Curves.easeOutCubic),
  );

  late int _from = widget.index;
  late int _to = widget.index;

  @override
  void didUpdateWidget(_JellyPill old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      // Jelly off: the pill glides to the new tab with one simple ease-out.
      _c.duration = Duration(milliseconds: Fx.nav ? 400 : 220);
      _from = _to;
      _to = widget.index;
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.slotWidth;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final forward = _to >= _from;
          final simple = Curves.easeOutCubic.transform(_c.value);
          final lead = Fx.nav ? _lead.value : simple;
          final trail = Fx.nav ? _trail.value : simple;
          final startT = forward ? trail : lead;
          final endT = forward ? lead : trail;
          final startEdge = _from * w + (_to - _from) * w * startT;
          final endEdge = _from * w + w + (_to - _from) * w * endT;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              PositionedDirectional(
                start: startEdge,
                top: 0,
                width: (endEdge - startEdge).clamp(0.0, double.infinity),
                height: widget.height,
                child: DecoratedBox(decoration: widget.decoration),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Translucent surface (bar, menu and "+" button): blur of the page behind it,
/// a tinted 72 % fill and a hairline border — the glass of Linear's menu.
class _LinearGlass extends StatelessWidget {
  final double radius;
  final Widget child;

  const _LinearGlass({required this.radius, required this.child});

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    final glass = Fx.glass;
    return CustomPaint(
      // No blurred shadow when glass is off (cheaper to paint).
      painter: glass ? _GlassShadowPainter(radius, _C.dropShadow) : null,
      foregroundPainter: _GlassRimPainter(
        radius,
        _C.rimTop,
        _C.hairline,
        _C.rimBottom,
      ),
      child: ClipRRect(
        borderRadius: r,
        child: glass
            ? BackdropFilter(
                filter: GlassFilter.blur(26, saturation: 1.8),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: _C.surface,
                    borderRadius: r,
                    // Light glaze on top, soft shade at the bottom: a gentle dome.
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [_C.glazeTop, const Color(0x00000000), _C.glazeBottom],
                      stops: const [0.0, 0.5, 1.0],
                    ),
                  ),
                  child: child,
                ),
              )
            : DecoratedBox(
                decoration: BoxDecoration(color: _C.solidSurface, borderRadius: r),
                child: child,
              ),
      ),
    );
  }
}

/// Soft shadow that is drawn ONLY outside the glass, so it never darkens
/// the blurred content seen through it.
class _GlassShadowPainter extends CustomPainter {
  final double radius;
  final Color color;

  const _GlassShadowPainter(this.radius, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final outside = Path.combine(
      PathOperation.difference,
      Path()..addRect(Rect.fromLTWH(-80, -80, size.width + 160, size.height + 160)),
      Path()..addRRect(rrect),
    );
    canvas.save();
    canvas.clipPath(outside);
    canvas.drawRRect(
      rrect.shift(const Offset(0, 6)),
      Paint()
        ..color = color
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlassShadowPainter old) =>
      old.radius != radius || old.color != color;
}

/// 1px rim: bright on top, fading to a faint line at the bottom.
class _GlassRimPainter extends CustomPainter {
  final double radius;
  final Color top;
  final Color mid;
  final Color bottom;

  const _GlassRimPainter(this.radius, this.top, this.mid, this.bottom);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.5),
      Radius.circular(radius - 0.5),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, mid, bottom],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_GlassRimPainter old) =>
      old.radius != radius ||
      old.top != top ||
      old.mid != mid ||
      old.bottom != bottom;
}

/// Tiny press feedback (replaces the ripple, which Linear does not have).
class _PressScale extends StatefulWidget {
  final VoidCallback? onTap;
  final Widget child;

  const _PressScale({required this.onTap, required this.child});

  @override
  State<_PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<_PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down && Fx.micro ? 0.92 : 1,
        duration: Fx.d(120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

class _MainTab extends StatelessWidget {
  final _NavItem item;
  final VoidCallback onTap;

  const _MainTab({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    // No ripple, no scale, no fill change: only the sliding pill shows the
    // selection (same icon, same colour, same weight for every tab).
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: LivaIconView(item.icon, size: 27, color: _C.active),
      ),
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
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: LivaIconView(LivaIcons.expand, size: 27, color: _C.active),
        ),
      ),
    );
  }
}

/// Last slot when the current page lives inside the menu: that page's icon
/// plus tiny up/down chevrons, exactly like Linear.
class _SplitButton extends StatelessWidget {
  final _NavItem item;
  final VoidCallback onSelect;

  const _SplitButton({super.key, required this.item, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onSelect,
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            LivaIconView(item.icon, size: 27, color: _C.active),
            const SizedBox(width: 2),
            LivaIconView(LivaIcons.expand, size: 14, color: _C.active),
          ],
        ),
      ),
    );
  }
}

/// A single row of the expanded menu: icon + label, same colour and weight
/// for every row. The selected row only gets the pill.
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: AnimatedContainer(
        duration: Fx.d(220),
        curve: Curves.easeOutCubic,
        height: 46,
        decoration: selected
            ? _C.raisedPill(46)
            : BoxDecoration(borderRadius: BorderRadius.circular(23)),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(23),
            splashFactory: NoSplash.splashFactory,
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            hoverColor: Colors.transparent,
            focusColor: Colors.transparent,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 0),
              child: Row(
                children: [
                  // Fixed 24 box: every icon has the same optical size and
                  // sits on the same vertical line as the label's x-height.
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Center(
                      child: LivaIconView(item.icon, size: 24, color: _C.active),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      tr(item.labelKey),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: _C.fontFamily,
                        fontFamilyFallback: const ['Vazirmatn'],
                        color: _C.active,
                        fontSize: 16,
                        height: 1.15,
                        letterSpacing: -0.2,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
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
  final VoidCallback? onTap;

  const _CreateButton({required this.visible, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedScale(
        scale: visible ? 1 : 0,
        duration: Fx.d(220),
        curve: Curves.easeOutBack,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: Fx.d(160),
          child: Semantics(
            button: true,
            label: tr('nav_create'),
            child: Tooltip(
              message: tr('nav_create'),
              child: _PressScale(
                onTap: onTap,
                // Same height as the bar, centred on the same line.
                child: SizedBox(
                  width: _NavigationbarviewState._createSize,
                  height: _NavigationbarviewState._createSize,
                  child: _LinearGlass(
                    radius: _NavigationbarviewState._createSize / 2,
                    child: Center(
                      child: LivaIconView(
                        LivaIcons.add,
                        size: 24,
                        color: _C.active,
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
