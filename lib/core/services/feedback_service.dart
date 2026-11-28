import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the user's email app with a prefilled bug report / suggestion.
abstract final class FeedbackService {
  static const String supportEmail = 'abolfazlrasti20@gmail.com';

  /// Returns true when an email app was opened.
  static Future<bool> send() async {
    final body = StringBuffer()
      ..writeln('Feedback type: (Bug / Suggestion / Other)')
      ..writeln()
      ..writeln('Description:')
      ..writeln()
      ..writeln()
      ..writeln('-------------------------')
      ..writeln(await _appLine())
      ..writeln(await _deviceLine())
      ..writeln('-------------------------');

    final uri = Uri.parse(
      'mailto:$supportEmail'
      '?subject=${Uri.encodeComponent('Liva Feedback')}'
      '&body=${Uri.encodeComponent(body.toString())}',
    );

    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  static Future<String> _appLine() async {
    try {
      final pkg = await PackageInfo.fromPlatform();
      return 'App version: ${pkg.version} (${pkg.buildNumber})';
    } catch (_) {
      return 'App version: unknown';
    }
  }

  static Future<String> _deviceLine() async {
    try {
      final a = await DeviceInfoPlugin().androidInfo;
      return 'Device: ${a.manufacturer} ${a.model}\n'
          'Android: ${a.version.release} (SDK ${a.version.sdkInt})';
    } catch (_) {
      return 'Device: unknown';
    }
  }
}
