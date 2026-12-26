// lib/models/verse_ref.dart
// 북마크, 형광펜, 메모가 공통으로 사용하는 구절 정보

/// 번역본이 지정되지 않았을 때 쓰는 기본 번역본.
const String kDefaultVersion = 'korv';

/// 앱에서 제외된 번역본은 기본 번역본으로 대체.
String resolveVersion(String? version) =>
    version == null || version == 'krv' || version == 'chisb'
        ? kDefaultVersion
        : version;

/// 본문이 빈 절(앞뒤 절에 합쳐진 절)에 화면에서만 보여 주는 안내 글. 말씀이 아니다.
/// 2026-12-24 전에는 이 글이 절 본문 자리에 들어가 말씀메모·표시·말씀 카드에 함께 저장되기도 했다.
/// 저장된 것을 읽을 때는 [storedVerseText] · [stripVerseNotice]로 걸러, 말씀처럼 보이거나 복사·검색·공유되지 않게 한다.
const kEmptyVerseNotice = '(이 번역본에는 본문이 없거나 앞뒤 절에 포함되어 있습니다)';

/// 저장된 절 본문 하나. 옛 안내 글만 들어 있으면 빈 글로 읽는다 (저장값은 건드리지 않는다).
String storedVerseText(Object? raw) => stripVerseNotice(raw is String ? raw : '');

/// 여러 절을 이은 글에서 옛 안내 글을 걷어 낸다. 안내 글뿐이었으면 빈 글이 된다.
String stripVerseNotice(String text) {
  if (!text.contains(kEmptyVerseNotice)) return text;
  return text
      .replaceAll(kEmptyVerseNotice, ' ')
      .replaceAll(RegExp(r' {2,}'), ' ')
      .trim();
}

class VerseRef {
  final String version;   // 'korv', 'kjv' 등
  final String bookKey;   // 'genesis'
  final String bookName;  // '창세기'
  final int chapter;      // 1
  final int verse;        // 1
  final String verseText; // "태초에 하나님이..."

  const VerseRef({
    required this.version,
    required this.bookKey,
    required this.bookName,
    required this.chapter,
    required this.verse,
    required this.verseText,
  });

  /// 유일 키 (검색/비교용)
  String get key => '${version}_${bookKey}_${chapter}_${verse}';

  /// 화면 표시용 레이블
  String get label => '$bookName $chapter:$verse';

  Map<String, dynamic> toJson() => {
        'version': version,
        'bookKey': bookKey,
        'bookName': bookName,
        'chapter': chapter,
        'verse': verse,
        'verseText': verseText,
      };

  factory VerseRef.fromJson(Map<String, dynamic> json) => VerseRef(
        version: resolveVersion(json['version'] as String?),
        bookKey: json['bookKey'] as String,
        bookName: json['bookName'] as String,
        chapter: (json['chapter'] as num).toInt(),
        verse: (json['verse'] as num).toInt(),
        verseText: storedVerseText(json['verseText']),
      );

  @override
  bool operator ==(Object other) =>
      other is VerseRef && other.key == key;

  @override
  int get hashCode => key.hashCode;
}
