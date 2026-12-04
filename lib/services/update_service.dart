import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../core/app_info.dart';

class UpdateInfo {
  final String version;
  final String notes;
  final String downloadUrl; // installer (.exe) au .apk ya kifaa hiki
  const UpdateInfo(this.version, this.notes, this.downloadUrl);
}

/// Inakagua GitHub Releases kuona kama kuna toleo jipya.
/// Inatumia intaneti KWA KUKAGUA TU; app inaendelea kufanya kazi offline kama kawaida.
class UpdateService {
  static bool get configured => !AppInfo.updateRepo.startsWith('OWNER/');

  /// Inarudisha UpdateInfo kama kuna toleo jipya, au null kama umeshaupdate.
  /// Inatupa kosa (exception) kama mtandao haupo.
  static Future<UpdateInfo?> check() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8);
    try {
      final uri = Uri.parse(
          'https://api.github.com/repos/${AppInfo.updateRepo}/releases/latest');
      final req = await client.getUrl(uri);
      req.headers.set('Accept', 'application/vnd.github+json');
      req.headers.set('User-Agent', 'e-laps-commas-updater');
      final res = await req.close().timeout(const Duration(seconds: 12));
      if (res.statusCode == 404) return null; // bado hakuna release
      if (res.statusCode != 200) {
        throw HttpException('GitHub ilijibu ${res.statusCode}');
      }
      final body = await res.transform(utf8.decoder).join();
      final json = jsonDecode(body) as Map<String, dynamic>;

      final tag = ((json['tag_name'] as String?) ?? '').replaceFirst('v', '');
      if (tag.isEmpty || !_isNewer(tag, AppInfo.version)) return null;

      final wantExt = Platform.isAndroid ? '.apk' : '.exe';
      String? url;
      for (final a in (json['assets'] as List? ?? const [])) {
        final name = ((a as Map)['name'] as String).toLowerCase();
        if (name.endsWith(wantExt)) {
          url = a['browser_download_url'] as String;
          break;
        }
      }
      url ??= json['html_url'] as String; // ukurasa wa release kama faili halipo
      return UpdateInfo(tag, (json['body'] as String?) ?? '', url);
    } finally {
      client.close();
    }
  }

  /// Je, a (mfano 1.2.0) ni mpya kuliko b (mfano 1.1.9)?
  static bool _isNewer(String a, String b) {
    List<int> parts(String v) =>
        v.split('+').first.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final x = parts(a), y = parts(b);
    for (var i = 0; i < 3; i++) {
      final xi = i < x.length ? x[i] : 0;
      final yi = i < y.length ? y[i] : 0;
      if (xi != yi) return xi > yi;
    }
    return false;
  }
}
