// lib/data/map/region_meta.dart
//
// 각 지역 카드 표시용 메타데이터 (한글 제목/부제/도시 수 등).
// overview_regions.dart의 라우팅/좌표 데이터와 분리.
// Phase 2부터 각 지역 실제 도시 데이터와 연동해 cityCount 자동 계산 예정.

class RegionMeta {
  final String id;
  final String titleKo;
  final String subtitle;
  /// 임시 숫자. Phase 2에서 실제 도시 데이터 소스와 연결 예정.
  final int cityCount;

  const RegionMeta({
    required this.id,
    required this.titleKo,
    required this.subtitle,
    required this.cityCount,
  });
}

const Map<String, RegionMeta> regionMetaMap = {
  'greece_rome': RegionMeta(
    id: 'greece_rome',
    titleKo: '그리스 · 로마',
    subtitle: '바울의 발자취와 초기 교회',
    cityCount: 8,
  ),
  'asia_minor': RegionMeta(
    id: 'asia_minor',
    titleKo: '소아시아',
    subtitle: '7교회와 바울의 선교',
    cityCount: 12,
  ),
  'canaan': RegionMeta(
    id: 'canaan',
    titleKo: '성지 (가나안)',
    subtitle: '약속의 땅, 12지파의 영토',
    cityCount: 50,
  ),
  'egypt_sinai': RegionMeta(
    id: 'egypt_sinai',
    titleKo: '이집트 · 시내',
    subtitle: '출애굽의 시작과 광야 40년',
    cityCount: 15,
  ),
  'mesopotamia': RegionMeta(
    id: 'mesopotamia',
    titleKo: '메소포타미아',
    subtitle: '아브라함의 고향과 바벨론 포로',
    cityCount: 8,
  ),
  'persia': RegionMeta(
    id: 'persia',
    titleKo: '페르시아',
    subtitle: '에스더와 다니엘의 무대',
    cityCount: 5,
  ),
};
