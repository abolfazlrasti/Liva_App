/// Result of an update check.
enum UpdateStatus { upToDate, available, failed }

class UpdateResult {
  final UpdateStatus status;
  final String? latestVersion;
  const UpdateResult(this.status, [this.latestVersion]);
}

/// Update checker. Not connected to any server yet: replace the body of
/// [check] with a request to your release endpoint when you have one.
abstract final class UpdateService {
  static Future<UpdateResult> check(String currentVersion) async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    // NOTE: fetch latest version, compare with [currentVersion].
    return const UpdateResult(UpdateStatus.upToDate);
  }
}
