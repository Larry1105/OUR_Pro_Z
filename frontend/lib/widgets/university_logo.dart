import 'package:material_ui/material_ui.dart';

/// 학교 로고 정보: 파일과 카드 색(로고의 대표색).
class UniversityLogoInfo {
  const UniversityLogoInfo(this.file, this.tint);

  final String file;
  final Color tint;

  String get asset => 'assets/images/univ/$file.png';
}

/// 로고가 있는 학교. 캠퍼스가 달라도 같은 로고를 쓰도록
/// 학교 이름의 괄호 앞부분(예: '한양대학교(ERICA)' → '한양대학교')으로 찾는다.
const Map<String, UniversityLogoInfo> _logos = {
  '서울대학교': UniversityLogoInfo('snu', Color(0xFF0F2F7F)),
  '연세대학교': UniversityLogoInfo('yonsei', Color(0xFF003876)),
  '고려대학교': UniversityLogoInfo('korea', Color(0xFF8B0029)),
  '서강대학교': UniversityLogoInfo('sogang', Color(0xFFB60005)),
  '성균관대학교': UniversityLogoInfo('skku', Color(0xFF2A8C3C)),
  '한양대학교': UniversityLogoInfo('hanyang', Color(0xFF0E4A84)),
  '중앙대학교': UniversityLogoInfo('cau', Color(0xFF2E6FBB)),
  '경희대학교': UniversityLogoInfo('khu', Color(0xFF9E1B20)),
  '한국외국어대학교': UniversityLogoInfo('hufs', Color(0xFF002D56)),
  '서울시립대학교': UniversityLogoInfo('uos', Color(0xFF0047A0)),
  '건국대학교': UniversityLogoInfo('konkuk', Color(0xFF3E9E31)),
  '동국대학교': UniversityLogoInfo('dongguk', Color(0xFFB8900A)),
  '홍익대학교': UniversityLogoInfo('hongik', Color(0xFF1B2A4A)),
  '숙명여자대학교': UniversityLogoInfo('sookmyung', Color(0xFF1A3D9A)),
  '이화여자대학교': UniversityLogoInfo('ewha', Color(0xFF00653A)),
  '국민대학교': UniversityLogoInfo('kookmin', Color(0xFF2056AE)),
  '숭실대학교': UniversityLogoInfo('soongsil', Color(0xFF0091B8)),
  '세종대학교': UniversityLogoInfo('sejong', Color(0xFFC8102E)),
  '단국대학교': UniversityLogoInfo('dankook', Color(0xFF0050AA)),
  '한국과학기술원': UniversityLogoInfo('kaist', Color(0xFF1B4C9C)),
  '울산과학기술원': UniversityLogoInfo('unist', Color(0xFF0A1D5A)),
  '대구경북과학기술원': UniversityLogoInfo('dgist', Color(0xFF1E78C8)),
};

UniversityLogoInfo? universityLogoFor(String universityName) {
  final base = universityName.split('(').first.trim();
  return _logos[base];
}

/// 흰 원 안에 학교 로고. 로고가 없는 학교는 [fallback]을 보여 준다.
class UniversityLogo extends StatelessWidget {
  const UniversityLogo({
    super.key,
    required this.universityName,
    required this.fallback,
    this.size = 44,
  });

  final String universityName;
  final Widget fallback;
  final double size;

  @override
  Widget build(BuildContext context) {
    final info = universityLogoFor(universityName);
    if (info == null) return fallback;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.06),
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xE6FFFFFF), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: info.tint.withValues(alpha: 0.18),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipOval(
        child: Image.asset(
          info.asset,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => fallback,
        ),
      ),
    );
  }
}
