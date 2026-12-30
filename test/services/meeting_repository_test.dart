import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:summsumm/models/meeting.dart';
import 'package:summsumm/services/meeting_repository.dart';

class _FakePaths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _FakePaths(this.path);

  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

void main() {
  test('overlapping saves of one meeting all succeed, the last one wins',
      () async {
    final dir = Directory.systemTemp.createTempSync('meetings');
    addTearDown(() => dir.deleteSync(recursive: true));
    PathProviderPlatform.instance = _FakePaths(dir.path);
    final repository = MeetingRepository();
    Meeting meeting(String title) => Meeting(
          id: 'm1',
          createdAt: DateTime(2026),
          durationSec: 1,
          audioPath: '',
          title: title,
          status: MeetingStatus.transcribing,
        );

    // Spread the saves over event loop turns, so that some start while another
    // one is between writing the temp file and renaming it.
    final saves = <Future<void>>[];
    for (var i = 0; i < 500; i++) {
      saves.add(repository.save(meeting('$i')));
      await Future<void>.delayed(Duration.zero);
    }
    await Future.wait(saves);

    expect((await repository.loadAll()).single.title, '499');
  });
}
