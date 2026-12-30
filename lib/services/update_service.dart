import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.tagName,
    required this.releaseName,
    required this.releaseUrl,
    this.apkDownloadUrl,
    this.releaseNotes,
  });

  final String tagName;
  final String releaseName;
  final String releaseUrl;
  final String? apkDownloadUrl;
  final String? releaseNotes;

  String get displayTag {
    var clean = tagName.trim();
    if (clean.startsWith('v') || clean.startsWith('V')) {
      clean = clean.substring(1);
    }
    var buildPart = '';
    final dashIndex = clean.lastIndexOf('-');
    if (dashIndex != -1) {
      final maybeBuild = int.tryParse(clean.substring(dashIndex + 1));
      if (maybeBuild != null) {
        buildPart = '.$maybeBuild';
        clean = clean.substring(0, dashIndex);
      }
    }
    final plusIndex = clean.indexOf('+');
    if (plusIndex != -1) {
      clean = clean.substring(0, plusIndex);
    }
    return '$clean$buildPart';
  }
}

class UpdateService extends ChangeNotifier {
  UpdateService._();

  static final UpdateService instance = UpdateService._();

  static const String currentVersion = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '0.1.0+1',
  );
  static const int currentBuild = int.fromEnvironment(
    'APP_BUILD',
    defaultValue: 0,
  );

  static const String _latestReleaseUrl =
      'https://api.github.com/repos/Chetan-KK/youtify/releases/latest';

  static String get displayVersion {
    final plusIndex = currentVersion.indexOf('+');
    final base = plusIndex != -1
        ? currentVersion.substring(0, plusIndex)
        : currentVersion;
    return '$base.$currentBuild';
  }

  AppUpdateInfo? _availableUpdate;
  bool _checking = false;
  bool _checkedOnce = false;

  AppUpdateInfo? get availableUpdate => _availableUpdate;
  bool get hasUpdate => _availableUpdate != null;
  bool get isChecking => _checking;

  Future<AppUpdateInfo?> checkForUpdate({bool force = false}) async {
    if (_checking || (_checkedOnce && !force)) {
      return _availableUpdate;
    }
    _checking = true;
    notifyListeners();

    try {
      final response = await http
          .get(
            Uri.parse(_latestReleaseUrl),
            headers: const {'Accept': 'application/vnd.github+json'},
          )
          .timeout(const Duration(seconds: 8));

      _checkedOnce = true;

      if (response.statusCode != 200) {
        return _availableUpdate;
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (data['draft'] == true || data['prerelease'] == true) {
        _availableUpdate = null;
        return null;
      }

      final tagName = (data['tag_name'] as String?)?.trim() ?? '';
      final htmlUrl =
          (data['html_url'] as String?)?.trim() ??
          'https://github.com/Chetan-KK/youtify/releases';
      final releaseName = (data['name'] as String?)?.trim();
      final body = (data['body'] as String?)?.trim();

      if (tagName.isEmpty || !_isRemoteNewer(tagName)) {
        _availableUpdate = null;
        return null;
      }

      String? apkUrl;
      final assets = data['assets'];
      if (assets is List) {
        for (final asset in assets) {
          if (asset is Map<String, dynamic>) {
            final name = (asset['name'] as String?) ?? '';
            final downloadUrl = asset['browser_download_url'] as String?;
            if (downloadUrl == null) continue;
            if (!kIsWeb && defaultTargetPlatform == TargetPlatform.linux) {
              if (name.endsWith('.deb')) {
                apkUrl = downloadUrl;
                break;
              }
            } else if (!kIsWeb &&
                defaultTargetPlatform == TargetPlatform.windows) {
              if (name.endsWith('.exe')) {
                apkUrl = downloadUrl;
                break;
              }
            } else {
              if (name.contains('arm64-v8a')) {
                apkUrl = downloadUrl;
                break;
              }
              if (name.endsWith('.apk') && apkUrl == null) {
                apkUrl = downloadUrl;
              }
            }
          }
        }
      }

      _availableUpdate = AppUpdateInfo(
        tagName: tagName,
        releaseName: (releaseName != null && releaseName.isNotEmpty)
            ? releaseName
            : tagName,
        releaseUrl: htmlUrl,
        apkDownloadUrl: apkUrl,
        releaseNotes: body,
      );
      return _availableUpdate;
    } catch (_) {
      return _availableUpdate;
    } finally {
      _checking = false;
      notifyListeners();
    }
  }

  static bool _isRemoteNewer(String remoteTag) {
    final remote = _ParsedVersion.parse(remoteTag);
    final local = _ParsedVersion.parse(displayVersion);
    return remote.compareTo(local) > 0;
  }
}

class _ParsedVersion implements Comparable<_ParsedVersion> {
  const _ParsedVersion(this.major, this.minor, this.patch, this.build);

  final int major;
  final int minor;
  final int patch;
  final int build;

  factory _ParsedVersion.parse(String raw) {
    var clean = raw.trim();
    if (clean.startsWith('v') || clean.startsWith('V')) {
      clean = clean.substring(1);
    }

    var build = 0;
    final dashIndex = clean.lastIndexOf('-');
    if (dashIndex != -1) {
      final maybeBuild = int.tryParse(clean.substring(dashIndex + 1));
      if (maybeBuild != null) {
        build = maybeBuild;
        clean = clean.substring(0, dashIndex);
      }
    }

    final plusIndex = clean.indexOf('+');
    if (plusIndex != -1) {
      clean = clean.substring(0, plusIndex);
    }

    final parts = clean.split('.');
    final major = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final minor = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    final patch = parts.length > 2 ? int.tryParse(parts[2]) ?? 0 : 0;
    if (build == 0 && parts.length > 3) {
      build = int.tryParse(parts[3]) ?? 0;
    }

    return _ParsedVersion(major, minor, patch, build);
  }

  @override
  int compareTo(_ParsedVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    if (patch != other.patch) return patch.compareTo(other.patch);
    return build.compareTo(other.build);
  }
}
