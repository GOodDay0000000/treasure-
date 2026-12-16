import 'package:bible_app/services/audio_bible_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('사람 목소리에 가까운 목소리가 먼저', () {
    final names = [
      'Microsoft Heami - Korean (Korean)',
      'ko-kr-x-ism-local',
      'Google 한국의',
      'Microsoft SunHi Online (Natural) - Korean (Korea)',
      'Yuna (향상됨)',
      'ko-kr-x-kod-network',
    ]..sort((a, b) => AudioBible.voiceScore(b).compareTo(AudioBible.voiceScore(a)));
    expect(names.first, contains('Natural'));
    expect(names[1], contains('향상됨'));
    expect(names.indexOf('Google 한국의'), lessThan(names.indexOf('Microsoft Heami - Korean (Korean)')));
    expect(names.indexOf('ko-kr-x-kod-network'), lessThan(names.indexOf('ko-kr-x-ism-local')));
  });

  test('소리 없이 지나간 절을 알아챈다', () {
    const v = '태초에 하나님이 천지를 창조하시니라';
    expect(AudioBible.wasSilent(v, Duration.zero), isTrue);
    expect(AudioBible.wasSilent(v, const Duration(seconds: 2)), isFalse);
    expect(AudioBible.wasSilent('', Duration.zero), isFalse); // 합쳐진 빈 절
  });

  test('번역본마다 읽는 언어', () {
    expect(AudioBible.langOf('korv'), 'ko-KR');
    expect(AudioBible.langOf('kjv'), 'en-US');
    expect(AudioBible.langOf('chiun'), 'zh-CN');
  });
}
