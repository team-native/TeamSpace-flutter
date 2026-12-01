import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:teamspace/core/network/api_exception.dart';
import 'package:teamspace/data/models/people_models.dart';
import 'package:teamspace/data/repositories/home_repository.dart';
import 'package:teamspace/data/repositories/people_repository.dart';
import 'package:teamspace/shared/widgets/default_profile_avatar.dart';
import 'package:teamspace/shared/widgets/state_views.dart';
import 'package:teamspace/shared/styles/app_shadows.dart';

/// 팀원 상세 화면.
/// - memberData에 id가 있으면 GET /people/{id} 로 상세를 불러와요.
/// - memberData가 없으면(마이스페이스 등에서 진입) GET /me 로 내 프로필을 보여줘요.
/// - 목록에서 넘겨준 name / role / department는 로딩 중에도 바로 보여줘요.
///
/// 참고: 서버에는 '기술 스택(skills)' 데이터가 없어서 그 섹션은 화면에서 뺐어요
/// (예전 목 데이터에만 있던 값이었어요).
class TeamMemberDetailScreen extends StatefulWidget {
  final Map<String, dynamic>? memberData;

  const TeamMemberDetailScreen({
    super.key,
    this.memberData,
  });

  @override
  State<TeamMemberDetailScreen> createState() => _TeamMemberDetailScreenState();
}

class _TeamMemberDetailScreenState extends State<TeamMemberDetailScreen> {
  static const Color _bgColor = Color(0xFFF6F7F9);
  static const Color _primaryBlue = Color(0xFF3182F6);
  static const Color _textDark = Color(0xFF191F28);
  static const Color _textSub = Color(0xFF8B95A1);

  /// 서버 avatarBackground 값 → 화면 색 (edit_profile_screen.dart와 같아요)
  static const Map<String, Color> _avatarColors = {
    'GRAY': Color(0xFFEBEBEB),
    'BLUE': Color(0xFFDBEAFE),
    'YELLOW': Color(0xFFFEF3C7),
    'GREEN': Color(0xFFDCFCE7),
    'PINK': Color(0xFFFCE7F3),
    'WHITE': Color(0xFFFFFFFF),
  };

  late String _name;
  late String _role;
  late String _department;
  String _email = '';
  String _photo = '';
  String _avatarBackground = '';
  List<PersonProject> _projects = [];

  bool _isLoading = true;
  String? _errorMessage;

  /// /people/{id}는 조직도 멤버 id("member-05")와 계정 숫자 id를 둘 다 받아줘요.
  String? get _memberId {
    final id = widget.memberData?['id'];
    if (id == null) return null;
    final s = '$id'.trim();
    return s.isEmpty ? null : s;
  }

  @override
  void initState() {
    super.initState();
    final data = widget.memberData;
    _name = data?['name']?.toString() ?? '';
    _role = data?['role']?.toString() ?? '';
    _department = data?['department']?.toString() ?? '';
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final id = _memberId;
      if (id != null) {
        final detail = await PeopleRepository.instance.getPerson(id);
        if (!mounted) return;
        setState(() {
          if (detail.name.isNotEmpty) _name = detail.name;
          if (detail.department.isNotEmpty) _department = detail.department;
          if (_role.isEmpty && detail.roles.isNotEmpty) {
            _role = detail.roles.join(' · ');
          }
          _email = detail.email;
          _photo = detail.photo;
          _avatarBackground = detail.avatarBackground;
          _projects = detail.projects;
          _isLoading = false;
        });
      } else {
        final me = await HomeRepository.instance.getMe();
        if (!mounted) return;
        setState(() {
          if (me.name.isNotEmpty) _name = me.name;
          if (me.dept.isNotEmpty) _department = me.dept;
          if (_role.isEmpty && me.roles.isNotEmpty) {
            _role = me.roles.join(' · ');
          }
          _email = me.email;
          _photo = me.photo;
          _avatarBackground = me.avatarBackground;
          _projects = me.projects
              .map((p) => PersonProject(name: p.name, role: p.role))
              .toList();
          _isLoading = false;
        });
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = '정보를 불러오지 못했어요.';
        _isLoading = false;
      });
    }
  }

  // 클립보드 복사
  Future<void> _copyText(String value, String message) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    _showSnack(message);
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // ───────────── 공통 위젯 ─────────────

  Widget _buildCircleButton({
    required IconData icon,
    required double iconSize,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(17),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFE5E8EB)),
        ),
        child: Icon(icon, color: _textDark, size: iconSize),
      ),
    );
  }

  Widget _buildCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppShadows.card,
      ),
      child: child,
    );
  }

  Widget _buildSectionTitle(String title) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.bold,
          color: _textDark,
          letterSpacing: -0.255,
        ),
      ),
    );
  }

  Widget _buildDivider({double vertical = 12}) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: vertical),
      child: const Divider(height: 1, color: Color(0xFFE5E8EB)),
    );
  }

  Widget _buildInfoRow(String label, String value, {bool isEmail = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 14, color: _textSub)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            softWrap: true,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: isEmail ? _primaryBlue : _textDark,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChip(String text, {required Color bg, required Color fg}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: fg,
        ),
      ),
    );
  }

  // ───────────── 화면 ─────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  _buildCircleButton(
                    icon: Icons.chevron_left_rounded,
                    iconSize: 16,
                    onTap: () => context.pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    _buildHeader(),
                    const SizedBox(height: 24),
                    _buildActionButtons(),
                    const SizedBox(height: 20),
                    ..._buildBody(),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(5),
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Color(0x0D000D1A),
                blurRadius: 6,
                offset: Offset(0, 1),
              ),
              BoxShadow(
                color: Color(0x213182F6),
                blurRadius: 20,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: DefaultProfileAvatar(
            size: 100,
            imageUrl: _photo,
            backgroundColor: _avatarColors[_avatarBackground] ??
                const Color(0xFFEAEAEA),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          _name,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: _textDark,
            letterSpacing: -0.48,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            if (_role.isNotEmpty)
              _buildChip(
                _role,
                bg: const Color(0xFFEEF4FF),
                fg: _primaryBlue,
              ),
            if (_department.isNotEmpty)
              _buildChip(
                _department,
                bg: const Color(0xFFF2F4F6),
                fg: _textSub,
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildActionButtons() {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 48,
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(16)),
              boxShadow: [
                BoxShadow(
                  color: Color(0x403182F6),
                  blurRadius: 8,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: ElevatedButton.icon(
              onPressed: () {
                if (_email.isEmpty) {
                  _showSnack('등록된 이메일이 없습니다.');
                  return;
                }
                _copyText(_email, '이메일 주소가 복사되었습니다.');
              },
              icon: const Icon(
                Icons.mail_outline_rounded,
                size: 18,
                color: Colors.white,
              ),
              label: const Text(
                '메일 보내기',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryBlue,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            height: 48,
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(16)),
              boxShadow: [
                BoxShadow(
                  color: Color(0x0F000D1A),
                  blurRadius: 8,
                  offset: Offset(0, 4),
                ),
                BoxShadow(
                  color: Color(0x08000D1A),
                  blurRadius: 2,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: ElevatedButton.icon(
              onPressed: () => _showSnack('메시지 기능은 추후 연결 예정입니다.'),
              icon: const Icon(
                Icons.chat_bubble_outline_rounded,
                size: 18,
                color: _textDark,
              ),
              label: const Text(
                '메시지',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: _textDark,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 로딩 / 에러 / 실제 내용
  List<Widget> _buildBody() {
    if (_isLoading) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }

    if (_errorMessage != null) {
      return [
        ErrorStateView(
          title: '정보를 불러오지 못했어요',
          message: _errorMessage,
          onRetry: _load,
        ),
      ];
    }

    // 값이 있는 항목만 보여줘요
    final infoRows = <Widget>[
      if (_department.isNotEmpty) _buildInfoRow('부서', _department),
      if (_role.isNotEmpty) _buildInfoRow('역할', _role),
      if (_email.isNotEmpty) _buildInfoRow('이메일', _email, isEmail: true),
    ];

    return [
      if (infoRows.isNotEmpty)
        _buildCard(
          child: Column(
            children: [
              for (int i = 0; i < infoRows.length; i++) ...[
                infoRows[i],
                if (i != infoRows.length - 1) _buildDivider(),
              ],
            ],
          ),
        ),
      if (_projects.isNotEmpty) ...[
        const SizedBox(height: 24),
        _buildSectionTitle('참여 중인 프로젝트'),
        const SizedBox(height: 12),
        _buildCard(
          child: Column(
            children: List.generate(_projects.length, (index) {
              final project = _projects[index];
              final isLast = index == _projects.length - 1;
              final initial =
              project.name.isEmpty ? '' : project.name.substring(0, 1);

              return Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEEF4FF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: Text(
                            initial,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: _primaryBlue,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          project.name,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: _textDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (!isLast) _buildDivider(vertical: 14),
                ],
              );
            }),
          ),
        ),
      ],
    ];
  }
}