import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../api/cooking_log_api.dart';

/// Hands a file to the system share sheet.
abstract interface class FileSharer {
  Future<void> shareJson(String filename, String content);
}

class PlatformFileSharer implements FileSharer {
  const PlatformFileSharer();

  @override
  Future<void> shareJson(String filename, String content) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}${Platform.pathSeparator}$filename');
    await file.writeAsString(content, flush: true);
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'application/json')], subject: filename));
  }
}

/// Exports the cooking history as a LifeStyleBuddy activity-exchange file (Docs/exchange-format). On demand and one
/// way: the user moves the file to LifeStyleBuddy themselves, and importing the same file twice counts it twice.
/// The server builds the file; the phone hands it on untouched.
class LifeStyleBuddyExport {
  LifeStyleBuddyExport(this._api, this._sharer, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final CookingLogApi _api;
  final FileSharer _sharer;
  final DateTime Function() _clock;

  /// Returns how many events were exported; 0 means there was nothing to export and nothing was shared.
  Future<int> run() async {
    final text = await _api.exportLifeStyleBuddy();
    final events = jsonDecode(text);
    if (events is! List) throw const FormatException('The export is not a JSON array.');
    if (events.isEmpty) return 0;

    final d = _clock();
    final stamp = '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    await _sharer.shareJson('recipes-lifestylebuddy-$stamp.json', text);
    return events.length;
  }
}
