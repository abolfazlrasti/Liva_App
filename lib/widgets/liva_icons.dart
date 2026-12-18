import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Liva's own icon set: thin rounded outline SVGs in assets/svg.
class LivaIcon {
  const LivaIcon(this.file);

  /// File name without the `liva_` prefix and `.svg` extension.
  final String file;

  String get asset => 'assets/svg/liva_$file.svg';
}

class LivaIconView extends StatelessWidget {
  const LivaIconView(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.strokeWidth = 1.5,
  });

  final LivaIcon icon;
  final double? size;
  final Color? color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24;
    final c = color ?? theme.color ?? const Color(0xFFFFFFFF);
    // Centered with loose constraints: inside a fixed-size box (a 43px tile,
    // a 36px button) the icon keeps its own [size] instead of being
    // stretched to fill the whole box.
    return Center(
      widthFactor: 1,
      heightFactor: 1,
      child: SvgPicture.asset(
        icon.asset,
        width: s,
        height: s,
        colorFilter: ColorFilter.mode(c, BlendMode.srcIn),
      ),
    );
  }
}

/// Semantic icon names used across Liva.
abstract final class LivaIcons {
  static const dashboard = LivaIcon('dashboard');
  static const daily = LivaIcon('daily');
  static const finance = LivaIcon('finance');
  static const calendar = LivaIcon('calendar');
  static const shopping = LivaIcon('shopping');
  static const deadline = LivaIcon('deadline');
  static const settings = LivaIcon('settings');
  static const add = LivaIcon('plus');
  static const expand = LivaIcon('chevron_up');
  static const alarm = LivaIcon('alarm');
  static const alarmAdd = LivaIcon('alarm');
  static const alarmOff = LivaIcon('alarm');
  static const alarmOn = LivaIcon('alarm');
  static const arrowLeft = LivaIcon('arrow_left');
  static const arrowRight = LivaIcon('arrow_right');
  static const award = LivaIcon('star');
  static const bag = LivaIcon('shopping');
  static const basket = LivaIcon('shopping');
  static const bellOff = LivaIcon('bell');
  static const bellRing = LivaIcon('bell');
  static const briefcase = LivaIcon('folder');
  static const broom = LivaIcon('refresh');
  static const calendarNote = LivaIcon('deadline');
  static const calendarRepeat = LivaIcon('repeat');
  static const car = LivaIcon('car');
  static const check = LivaIcon('check');
  static const crown = LivaIcon('crown');
  static const checkCircle = LivaIcon('check_circle');
  static const chevronDown = LivaIcon('chevron_down');
  static const chevronLeft = LivaIcon('chevron_left');
  static const chevronRight = LivaIcon('chevron_right');
  static const circle = LivaIcon('circle');
  static const clock = LivaIcon('clock');
  static const close = LivaIcon('close');
  static const download = LivaIcon('download');
  static const edit = LivaIcon('edit');
  static const errorCircle = LivaIcon('warning');
  static const event = LivaIcon('calendar');
  static const eye = LivaIcon('eye');
  static const eyeOff = LivaIcon('eye_off');
  static const feedback = LivaIcon('chat');
  static const flag = LivaIcon('target');
  static const food = LivaIcon('food');
  static const gift = LivaIcon('gift');
  static const gym = LivaIcon('gym');
  static const health = LivaIcon('health');
  static const home = LivaIcon('home');
  static const hourglass = LivaIcon('deadline');
  static const language = LivaIcon('language');
  static const laptop = LivaIcon('notebook');
  static const minus = LivaIcon('minus');
  static const minusCircle = LivaIcon('minus');
  static const moon = LivaIcon('moon');
  static const more = LivaIcon('more');
  static const movie = LivaIcon('image');
  static const pieChart = LivaIcon('pie_chart');
  static const plusCircle = LivaIcon('plus');
  static const priority = LivaIcon('warning');
  static const profile = LivaIcon('profile');
  static const receipt = LivaIcon('receipt');
  static const refresh = LivaIcon('refresh');
  static const repeat = LivaIcon('repeat');
  static const savings = LivaIcon('savings');
  static const school = LivaIcon('notebook');
  static const search = LivaIcon('search');
  static const searchOff = LivaIcon('search');
  static const shield = LivaIcon('lock');
  static const smartphone = LivaIcon('phone');
  static const store = LivaIcon('shopping');
  static const subscriptions = LivaIcon('card');
  static const sun = LivaIcon('sun');
  static const systemUpdate = LivaIcon('download');
  static const theme = LivaIcon('theme');
  static const sliders = LivaIcon('sliders');
  static const today = LivaIcon('calendar');
  static const trash = LivaIcon('trash');
  static const trendUp = LivaIcon('trend_up');
  static const undo = LivaIcon('refresh');
  static const uploadFile = LivaIcon('upload');
  static const viewWeek = LivaIcon('calendar');
}
