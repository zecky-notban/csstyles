import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<String> probeStorage() async {
  final Directory directory = await getApplicationSupportDirectory();
  await directory.create(recursive: true);

  final File probe = File(p.join(directory.path, '.startup_probe'));
  final String token = DateTime.now().microsecondsSinceEpoch.toString();

  try {
    await probe.writeAsString(token, flush: true);
    final String readBack = await probe.readAsString();
    if (readBack != token) {
      throw StateError('Storage read-back did not match the written value.');
    }
  } finally {
    if (await probe.exists()) {
      await probe.delete();
    }
  }

  return 'App-private storage is writable.';
}

String platformLabel() =>
    '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';
