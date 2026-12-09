import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';

typedef JsonMap = Map<String, dynamic>;
typedef JsonList = List;

class AdvisorHomePage extends StatefulWidget {
  final String apiBase;

  const AdvisorHomePage({
    super.key,
    this.apiBase = 'https://dacn-onwe.onrender.com/api',
  });

  @override
  State<AdvisorHomePage> createState() => _AdvisorHomePageState();
}

class _AdvisorHomePageState extends State<AdvisorHomePage> {
  static const Color _bgMint = Color(0xFFF2F9F5);
  static const Color _cardSurface = Color(0xFFFCFDFC);
  static const Color _cardBorder = Color(0xFFC6E3D5);
  static const Color _forestText = Color(0xFF0F382A);
  static const Color _primaryGreen = Color(0xFF1F7A5C);

  bool _loading = true;
  bool _sendingWarning = false;
  String? _error;

  JsonList _classes = [];
  String? _selectedClassCode;
  String _selectedSemester = '';
  JsonList _students = [];
  JsonList _warningsSent = [];

  String? _warningStudentCode;
  String? _warningCourseCode;
  String _mucCanhBao = 'Thư cảnh báo CVHT';
  bool _guiPhuHuynh = true;
  final _tieuDeCtrl = TextEditingController();
  final _lyDoCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadOverview();
  }

  @override
  void dispose() {
    _tieuDeCtrl.dispose();
    _lyDoCtrl.dispose();
    super.dispose();
  }

  JsonList _toMapList(dynamic raw) {
    if (raw is! List) return [];
    return raw
        .whereType()
        .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
        .toList();
  }

  Future<void> _loadOverview() async {
    final code = (AuthSession.instance.userCode ?? '').trim();
    if (code.isEmpty) {
      setState(() {
        _loading = false;
        _error = 'Không tìm thấy mã cố vấn học tập trong phiên đăng nhập.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final params = <String>[];
      if (_selectedClassCode != null && _selectedClassCode!.isNotEmpty) {
        params.add(
          'maLopHanhChinh=${Uri.encodeComponent(_selectedClassCode!)}',
        );
      }
      if (_selectedSemester.isNotEmpty) {
        params.add('maHocKy=${Uri.encodeComponent(_selectedSemester)}');
      }
      final query = params.isEmpty ? '' : '?${params.join('&')}';

      final res = await http
          .get(Uri.parse('${widget.apiBase}/co-van/$code/tong-quan$query'))
          .timeout(const Duration(seconds: 10));
      final body = jsonDecode(res.body);

      if (!mounted) return;
      if (res.statusCode == 200 && body is Map && body['success'] == true) {
        final classes = _toMapList(body['classes']);
        final students = _toMapList(body['students']);
        final activeClass = body['activeClass'] is Map
            ? body['activeClass']['MaLopHanhChinh']?.toString()
            : null;

        setState(() {
          _classes = classes;
          _selectedClassCode =
              activeClass ??
              (classes.isNotEmpty
                  ? classes.first['MaLopHanhChinh'].toString()
                  : null);
          _students = students;
          _warningsSent = _toMapList(body['warningsSent']);
          if (students.isNotEmpty) {
            final exists = students.any(
              (s) => s['MaSinhVien'].toString() == _warningStudentCode,
            );
            if (!exists) {
              _warningStudentCode = students.first['MaSinhVien'].toString();
            }
          } else {
            _warningStudentCode = null;
          }
          _loading = false;
        });
      } else {
        setState(() {
          _error =
              body['message']?.toString() ??
              'Không tải được dữ liệu cố vấn học tập.';
          _loading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Lỗi tải dữ liệu CVHT: $e';
        _loading = false;
      });
    }
  }

  Future<void> _sendScoreWarning() async {
    final code = (AuthSession.instance.userCode ?? '').trim();
    final mssv = (_warningStudentCode ?? '').trim();
    final tieuDe = _tieuDeCtrl.text.trim();
    final lyDo = _lyDoCtrl.text.trim();

    if (code.isEmpty || mssv.isEmpty || tieuDe.isEmpty || lyDo.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Vui lòng chọn sinh viên và nhập đủ Tiêu đề, Lý do cảnh báo điểm số.',
          ),
        ),
      );
      return;
    }

    setState(() => _sendingWarning = true);
    try {
      JsonMap? selectedGrade;
      final st = _students.firstWhere(
        (s) => s['MaSinhVien'].toString() == mssv,
        orElse: () => {},
      );
      final bangDiem = _toMapList(st['bangDiem']);
      if (_warningCourseCode != null && _warningCourseCode!.isNotEmpty) {
        selectedGrade = bangDiem.firstWhere(
          (g) => g['MaMonHoc'].toString() == _warningCourseCode,
          orElse: () => {},
        );
      }

      final payload = {
        'MaSinhVien': mssv,
        'MaHocKy': _selectedSemester.isNotEmpty
            ? _selectedSemester
            : (selectedGrade?['MaHocKy'] ?? st['HocKyTongKet']),
        'MucCanhBao': _mucCanhBao,
        'TieuDe': tieuDe,
        'LyDo': lyDo,
        'MaMonHoc':
            (_warningCourseCode != null && _warningCourseCode!.isNotEmpty)
            ? _warningCourseCode
            : null,
        'MaLopHocPhan': selectedGrade?['MaLopHocPhan'],
        'GuiPhuHuynh': _guiPhuHuynh,
      };

      final res = await http
          .post(
            Uri.parse('${widget.apiBase}/co-van/$code/canh-bao-diem'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));
      final body = jsonDecode(res.body);

      if (!mounted) return;
      if (res.statusCode == 200 || res.statusCode == 201) {
        _tieuDeCtrl.clear();
        _lyDoCtrl.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              body['message']?.toString() ??
                  'Đã gửi cảnh báo điểm số cho sinh viên và phụ huynh.',
            ),
          ),
        );
        await _loadOverview();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              body['message']?.toString() ?? 'Không thể gửi cảnh báo.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sendingWarning = false);
    }
  }

  Widget _buildStatChip({
    required IconData icon,
    required String label,
    required String value,
    required Color bgColor,
    required Color fgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: fgColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: fgColor),
          const SizedBox(width: 6),
          Text(
            '$label: ',
            style: TextStyle(
              fontSize: 12,
              color: fgColor.withValues(alpha: 0.85),
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              color: fgColor,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget content;
    if (_loading) {
      content = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadOverview,
                child: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
    } else if (_classes.isEmpty) {
      content = const Center(
        child: Text('Tài khoản chưa được phân công lớp hành chính nào.'),
      );
    } else {
      final bannedStudentCount = _students
          .where((s) => _toMapList(s['monCamThi']).isNotEmpty)
          .length;
      final warnedStudentCount = _students.where((s) {
        final b = _toMapList(s['monCamThi']);
        final w = _toMapList(s['monNghiNhieu']);
        return b.isNotEmpty || w.isNotEmpty;
      }).length;

      content = DefaultTabController(
        length: 3,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: Column(
            children: [
              Card(
                color: _cardSurface,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: _cardBorder),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SizedBox(
                            width: 310,
                            child: DropdownButtonFormField<String>(
                              value: _selectedClassCode,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Lớp hành chính phụ trách',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                              items: [
                                for (final c in _classes)
                                  DropdownMenuItem<String>(
                                    value: c['MaLopHanhChinh'].toString(),
                                    child: Text(
                                      '${c['MaLopHanhChinh']} - ${c['TenLopHanhChinh']}',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (val) async {
                                if (val != null) {
                                  setState(() {
                                    _selectedClassCode = val;
                                    _warningCourseCode = null;
                                  });
                                  await _loadOverview();
                                }
                              },
                            ),
                          ),
                          SizedBox(
                            width: 190,
                            child: DropdownButtonFormField<String>(
                              value: _selectedSemester,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Lọc theo học kỳ',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: '',
                                  child: Text('Tất cả học kỳ'),
                                ),
                                DropdownMenuItem(
                                  value: '20251',
                                  child: Text('HK 20251'),
                                ),
                                DropdownMenuItem(
                                  value: '20252',
                                  child: Text('HK 20252'),
                                ),
                                DropdownMenuItem(
                                  value: '20261',
                                  child: Text('HK 20261'),
                                ),
                              ],
                              onChanged: (val) async {
                                setState(() => _selectedSemester = val ?? '');
                                await _loadOverview();
                              },
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _loadOverview,
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Làm mới'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildStatChip(
                            icon: Icons.groups_rounded,
                            label: 'Sĩ số',
                            value: '${_students.length} SV',
                            bgColor: const Color(0xFFE6F4EE),
                            fgColor: _forestText,
                          ),
                          _buildStatChip(
                            icon: Icons.block_rounded,
                            label: 'Bị cấm thi',
                            value: '$bannedStudentCount SV',
                            bgColor: const Color(0xFFFDE8E8),
                            fgColor: const Color(0xFF9B1C1C),
                          ),
                          _buildStatChip(
                            icon: Icons.warning_amber_rounded,
                            label: 'Nghỉ nhiều / Cảnh báo',
                            value: '$warnedStudentCount SV',
                            bgColor: const Color(0xFFFEF3C7),
                            fgColor: const Color(0xFF92400E),
                          ),
                          _buildStatChip(
                            icon: Icons.mark_email_read_outlined,
                            label: 'Cảnh báo đã gửi',
                            value: '${_warningsSent.length}',
                            bgColor: const Color(0xFFDBEAFE),
                            fgColor: const Color(0xFF1E40AF),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TabBar(
                        labelColor: _primaryGreen,
                        unselectedLabelColor: const Color(0xFF475569),
                        indicatorColor: _primaryGreen,
                        indicatorWeight: 3,
                        tabs: [
                          const Tab(
                            icon: Icon(Icons.school_outlined, size: 20),
                            text: 'Điểm & Lớp SV',
                          ),
                          Tab(
                            icon: const Icon(Icons.block_outlined, size: 20),
                            text: 'DS Cấm thi ($warnedStudentCount)',
                          ),
                          Tab(
                            icon: const Icon(
                              Icons.warning_amber_outlined,
                              size: 20,
                            ),
                            text: 'Gửi cảnh báo (${_warningsSent.length})',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: TabBarView(
                  children: [
                    _buildStudentGradesTab(),
                    _buildBannedListTab(),
                    _buildWarningTab(),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ColoredBox(
      color: _bgMint,
      child: Material(type: MaterialType.transparency, child: content),
    );
  }

  Widget _buildStudentGradesTab() {
    if (_students.isEmpty) {
      return const Center(child: Text('Lớp này chưa có danh sách sinh viên.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: _students.length,
      itemBuilder: (context, idx) {
        final s = _students[idx];
        final mssv = s['MaSinhVien'].toString();
        final grades = _toMapList(s['bangDiem']);
        final parents = _toMapList(s['phuHuynh']);
        final noTc = int.tryParse('${s['SoTinChiNo'] ?? 0}') ?? 0;

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          color: _cardSurface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: _cardBorder),
          ),
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 4,
              ),
              leading: CircleAvatar(
                backgroundColor: const Color(0xFFD0EFE0),
                foregroundColor: _forestText,
                child: Text(
                  '${idx + 1}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${s['HoTenSinhVien']} ($mssv)',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                        color: _forestText,
                      ),
                    ),
                  ),
                  if (noTc > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFDE8E8),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Nợ $noTc TC',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF9B1C1C),
                        ),
                      ),
                    ),
                ],
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'GPA: ${s['DiemGPA'] ?? '-'}  •  CPA: ${s['DiemCPA'] ?? '-'}  •  ${s['TrangThaiHocTap'] ?? ''}${parents.isNotEmpty ? '  •  PH: ${parents.map((p) => p['HoTenPhuHuynh']).join(', ')}' : ''}',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  child: grades.isEmpty
                      ? const Align(
                          alignment: Alignment.centerLeft,
                          child: Text('Chưa có dữ liệu điểm học phần.'),
                        )
                      : Column(
                          children: [
                            for (final g in grades)
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 6),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: _bgMint,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: _cardBorder),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${g['MaMonHoc']} - ${g['TenMonHoc']} (${g['SoTinChi']} TC • HK ${g['MaHocKy']})',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                              color: _forestText,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            'GK: ${g['DiemGiuaKy'] ?? '-'}  |  CK: ${g['DiemCuoiKy'] ?? '-'}  |  Trạng thái: ${g['TrangThaiMon'] ?? ''}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _cardSurface,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: _cardBorder),
                                      ),
                                      child: Text(
                                        '${g['DiemTongKet'] ?? '-'} (${g['DiemChu'] ?? '-'})',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12.5,
                                          color: _primaryGreen,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBannedListTab() {
    final studentsWithBanned = _students.where((s) {
      final banned = _toMapList(s['monCamThi']);
      final warned = _toMapList(s['monNghiNhieu']);
      return banned.isNotEmpty || warned.isNotEmpty;
    }).toList();

    if (studentsWithBanned.isEmpty) {
      return Card(
        color: _cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: _cardBorder),
        ),
        child: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Không có sinh viên nào bị cấm thi hoặc nghỉ nhiều trong lớp này.',
              style: TextStyle(fontSize: 13.5, color: _forestText),
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: studentsWithBanned.length,
      itemBuilder: (context, idx) {
        final s = studentsWithBanned[idx];
        final banned = _toMapList(s['monCamThi']);
        final warned = _toMapList(s['monNghiNhieu']);

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          color: _cardSurface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: banned.isNotEmpty ? const Color(0xFFF87171) : _cardBorder,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${s['HoTenSinhVien']} (${s['MaSinhVien']})',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                        color: _forestText,
                      ),
                    ),
                    if (banned.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFDE8E8),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Cấm thi: ${banned.length} môn',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF9B1C1C),
                          ),
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Nghỉ nhiều: ${warned.length} môn',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (final item in warned) ...[
                  Builder(
                    builder: (_) {
                      final isBan =
                          item['BiCamThi'] == true ||
                          item['TrangThaiChuyenCan'] == 'CamThi';
                      return Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isBan
                              ? const Color(0xFFFDE8E8)
                              : const Color(0xFFFEF9C3),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${isBan ? "[BỊ CẤM THI]" : "[NGHỈ NHIỀU]"} ${item['MaMonHoc']} - ${item['TenMonHoc']} (HK ${item['MaHocKy']})\nTổng buổi: ${item['TongSoBuoi'] ?? 0}  •  Vắng KP: ${item['SoBuoiVangKhongPhep'] ?? 0}  •  Vắng CP: ${item['SoBuoiVangCoPhep'] ?? 0}  •  Trễ: ${item['SoBuoiDiTre'] ?? 0}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: isBan
                                ? const Color(0xFF9B1C1C)
                                : const Color(0xFF713F12),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildWarningFormCard(JsonList studentGrades) {
    return Card(
      color: _cardSurface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: _cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD0EFE0),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.notification_important_outlined,
                    size: 18,
                    color: _primaryGreen,
                  ),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'GỬI CẢNH BÁO ĐIỂM SỐ CHO SINH VIÊN & PHỤ HUYNH',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      color: _forestText,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _warningStudentCode,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Chọn sinh viên trong lớp',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              items: [
                for (final s in _students)
                  DropdownMenuItem<String>(
                    value: s['MaSinhVien'].toString(),
                    child: Text(
                      '${s['HoTenSinhVien']} (${s['MaSinhVien']}) • GPA: ${s['DiemGPA'] ?? '-'} • CPA: ${s['DiemCPA'] ?? '-'}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (val) {
                setState(() {
                  _warningStudentCode = val;
                  _warningCourseCode = null;
                });
              },
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, box) {
                final sideBySide = box.maxWidth >= 520;
                final courseField = DropdownButtonFormField<String>(
                  value: _warningCourseCode ?? '',
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Môn học liên quan (tùy chọn)',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('Cảnh báo chung / Điểm GPA-CPA'),
                    ),
                    for (final g in studentGrades)
                      DropdownMenuItem<String>(
                        value: g['MaMonHoc'].toString(),
                        child: Text(
                          '${g['MaMonHoc']} - ${g['TenMonHoc']} (GK: ${g['DiemGiuaKy'] ?? '-'} | TK: ${g['DiemTongKet'] ?? '-'})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (val) => setState(() => _warningCourseCode = val),
                );

                final levelField = DropdownButtonFormField<String>(
                  value: _mucCanhBao,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Mức cảnh báo',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'Thư cảnh báo CVHT',
                      child: Text('Thư cảnh báo CVHT'),
                    ),
                    DropdownMenuItem(
                      value: 'Cảnh báo học tập mức 1',
                      child: Text('Cảnh báo học tập mức 1'),
                    ),
                    DropdownMenuItem(
                      value: 'Cảnh báo học tập mức 2',
                      child: Text('Cảnh báo học tập mức 2'),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => _mucCanhBao = val);
                  },
                );

                if (!sideBySide) {
                  return Column(
                    children: [
                      courseField,
                      const SizedBox(height: 10),
                      levelField,
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(flex: 3, child: courseField),
                    const SizedBox(width: 10),
                    Expanded(flex: 2, child: levelField),
                  ],
                );
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _tieuDeCtrl,
              decoration: const InputDecoration(
                labelText: 'Tiêu đề cảnh báo điểm số',
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _lyDoCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Nội dung / Lý do cảnh báo điểm số',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: _guiPhuHuynh,
                      activeColor: _primaryGreen,
                      onChanged: (val) => setState(() => _guiPhuHuynh = val),
                    ),
                    const SizedBox(width: 4),
                    const Text(
                      'Gửi đồng thời cho phụ huynh sinh viên',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _forestText,
                      ),
                    ),
                  ],
                ),
                FilledButton.icon(
                  onPressed: _sendingWarning ? null : _sendScoreWarning,
                  style: FilledButton.styleFrom(
                    backgroundColor: _primaryGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                  ),
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: Text(_sendingWarning ? 'Đang gửi...' : 'Gửi cảnh báo'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWarningHistorySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: _cardSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _cardBorder),
          ),
          child: Row(
            children: [
              const Icon(Icons.history_rounded, size: 18, color: _primaryGreen),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'LỊCH SỬ CẢNH BÁO ĐÃ GỬI CỦA LỚP (${_warningsSent.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: _forestText,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (_warningsSent.isEmpty)
          Card(
            color: _cardSurface,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: _cardBorder),
            ),
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: Text('Chưa có cảnh báo nào được gửi cho lớp này.'),
              ),
            ),
          ),
        for (final w in _warningsSent)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            color: _cardSurface,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: _cardBorder),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          '${w['TieuDe']} — ${w['HoTenSinhVien']} (${w['MaSinhVien']})',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: _forestText,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${w['MucCanhBao'] ?? ''}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${w['LyDo'] ?? ''}',
                    style: const TextStyle(fontSize: 12.5, height: 1.35),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Gửi PH: ${w['GuiPhuHuynh'] == true || w['GuiPhuHuynh'] == 1 ? 'Có (${w['SoPhuHuynhDaNhan'] ?? 0} PH)' : 'Không'}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _primaryGreen,
                    ),
                  ),
                  if (w['PhanHoiPhuHuynh'] != null &&
                      w['PhanHoiPhuHuynh'].toString().trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _bgMint,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _cardBorder),
                      ),
                      child: Text(
                        'PH phản hồi: ${w['PhanHoiPhuHuynh']}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _forestText,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildWarningTab() {
    final currentStudent = _students.firstWhere(
      (s) => s['MaSinhVien'].toString() == _warningStudentCode,
      orElse: () => _students.isNotEmpty ? _students.first : {},
    );
    final studentGrades = _toMapList(currentStudent['bangDiem']);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;
        if (isWide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: _buildWarningFormCard(studentGrades),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 5,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: _buildWarningHistorySection(),
                ),
              ),
            ],
          );
        }

        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            _buildWarningFormCard(studentGrades),
            const SizedBox(height: 12),
            _buildWarningHistorySection(),
          ],
        );
      },
    );
  }
}
