import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../auth/auth_session.dart';
import '../../sinhvien/student_notices_page.dart';

class StudentHomePage extends StatefulWidget {
  const StudentHomePage({super.key});

  @override
  State<StudentHomePage> createState() => _StudentHomePageState();
}

class _StudentHomePageState extends State<StudentHomePage> {
  static const Color _bgDarkEmerald = Color(0xFF14362B);
  static const Color _cardEmerald = Color(0xFF1D493B);
  static const Color _cardElevated = Color(0xFF255B4A);
  static const Color _borderEmerald = Color(0xFF397A64);
  static const Color _accentMint = Color(0xFF6EE7B7);
  static const Color _accentGold = Color(0xFFFCD34D);
  static const Color _textLight = Color(0xFFECFDF5);
  static const Color _textMuted = Color(0xFFA7F3D0);

  // Đổi thành https://dacn-onwe.onrender.com/api nếu chạy trên Android Emulator
  static const String _apiBase = 'https://dacn-onwe.onrender.com/api';

  bool _isLoading = true;
  String? _errorMessage;

  dynamic _studentData;
  List _semestersData = [];
  List _gradesData = [];
  List _warningsData = [];
  String? _selectedSemester;
  String? _loadedMssv;

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), v));
    }
    return {};
  }

  List _mapItems(dynamic listValue) {
    final result = [];
    if (listValue is Iterable) {
      for (final item in listValue) {
        if (item is Map) {
          result.add(_asMap(item));
        }
      }
    }
    return result;
  }

  @override
  void initState() {
    super.initState();
    AuthSession.instance.addListener(_onSessionChanged);
    _fetchFromDatabase();
  }

  @override
  void dispose() {
    AuthSession.instance.removeListener(_onSessionChanged);
    super.dispose();
  }

  void _onSessionChanged() {
    final currentMssv = (AuthSession.instance.userCode ?? '').trim();
    if (currentMssv.isEmpty) {
      if (!mounted) return;
      setState(() {
        _loadedMssv = null;
        _studentData = null;
        _semestersData = [];
        _gradesData = [];
        _warningsData = [];
        _selectedSemester = null;
        _isLoading = false;
        _errorMessage = null;
      });
      return;
    }
    if (currentMssv != _loadedMssv) {
      _fetchFromDatabase();
    }
  }

  Future<void> _openNoticesPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const StudentNoticesPage()),
    );
    if (mounted) {
      _fetchFromDatabase();
    }
  }

  Future<void> _fetchFromDatabase() async {
    final mssv = (AuthSession.instance.userCode ?? '').trim();
    if (mssv.isEmpty) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Không tìm thấy Mã sinh viên từ phiên đăng nhập.';
      });
      return;
    }

    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await http
          .get(Uri.parse('$_apiBase/sinhvien/$mssv/bang-diem'))
          .timeout(const Duration(seconds: 10));

      final body = _asMap(jsonDecode(response.body));

      if (response.statusCode == 200) {
        final semList = _mapItems(body['semesters']);
        final gradeList = _mapItems(body['grades']);
        final warningList = _mapItems(body['warnings']);

        final codes = <String>{};
        for (final item in semList) {
          final s = _asMap(item);
          if (s['MaHocKy'] != null) codes.add(s['MaHocKy'].toString());
        }
        for (final item in gradeList) {
          final g = _asMap(item);
          if (g['MaHocKy'] != null) codes.add(g['MaHocKy'].toString());
        }

        String nextSemester = _selectedSemester ?? '';
        if (nextSemester.isEmpty || !codes.contains(nextSemester)) {
          nextSemester = codes.isNotEmpty ? codes.first : '';
        }

        if (!mounted) return;
        setState(() {
          _loadedMssv = mssv;
          _studentData = _asMap(body['student']);
          _semestersData = semList;
          _gradesData = gradeList;
          _warningsData = warningList;
          _selectedSemester = nextSemester.isEmpty ? null : nextSemester;
          _isLoading = false;
        });
      } else {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _errorMessage =
              body['message']?.toString() ??
              'Không thể truy vấn dữ liệu sinh viên từ CSDL.';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage =
            'Lỗi kết nối tới backend ($_apiBase). Hãy kiểm tra Node.js server và SQL Server đang chạy.';
      });
    }
  }

  Map<String, dynamic> _findSemesterSummary() {
    if (_selectedSemester == null) return {};
    for (final item in _semestersData) {
      final s = _asMap(item);
      if (s['MaHocKy']?.toString() == _selectedSemester) return s;
    }
    return {};
  }

  Map<String, dynamic> _findLatestSummary() {
    for (final item in _semestersData) {
      return _asMap(item);
    }
    return {};
  }

  String _escapeCsvCell(dynamic value) {
    final text = (value ?? '').toString().replaceAll('"', '""');
    return '"$text"';
  }

  String _buildCsv({String? onlySemester}) {
    final sv = _asMap(_studentData);
    final sb = StringBuffer();
    sb.write('\uFEFF');
    sb.writeln(
      'MaSinhVien,HoTen,LopHanhChinh,MaHocKy,MaMonHoc,TenMonHoc,SoTinChi,TyLeGiuaKy,TyLeCuoiKy,DiemGiuaKy,DiemCuoiKy,DiemTongKet,DiemChu,DiemHe4,TrangThaiMon',
    );

    for (final item in _gradesData) {
      final g = _asMap(item);
      if (onlySemester != null && g['MaHocKy']?.toString() != onlySemester) {
        continue;
      }
      sb.writeln(
        [
          _escapeCsvCell(sv['MaSinhVien']),
          _escapeCsvCell(sv['HoTen']),
          _escapeCsvCell(sv['MaLopHanhChinh']),
          _escapeCsvCell(g['MaHocKy']),
          _escapeCsvCell(g['MaMonHoc']),
          _escapeCsvCell(g['TenMonHoc']),
          '${g['SoTinChi'] ?? ''}',
          '${g['TyLeGiuaKy'] ?? ''}',
          '${g['TyLeCuoiKy'] ?? ''}',
          '${g['DiemGiuaKy'] ?? ''}',
          '${g['DiemCuoiKy'] ?? ''}',
          '${g['DiemTongKet'] ?? ''}',
          _escapeCsvCell(g['DiemChu']),
          '${g['DiemHe4'] ?? ''}',
          _escapeCsvCell(g['TrangThaiMon']),
        ].join(','),
      );
    }
    return sb.toString();
  }

  Future<void> _exportTranscript({String? semesterCode}) async {
    final sv = _asMap(_studentData);
    final mssv = (sv['MaSinhVien'] ?? AuthSession.instance.userCode ?? 'SV')
        .toString();
    final fileName = semesterCode == null
        ? 'BangDiem_DayDu_$mssv.csv'
        : 'BangDiem_HK_${semesterCode}_$mssv.csv';
    final csv = _buildCsv(onlySemester: semesterCode);

    if (kIsWeb) {
      if (!mounted) return;
      _showCsvDialog(fileName: fileName, csvContent: csv);
      return;
    }

    try {
      final file = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}$fileName',
      );
      await file.writeAsString(csv, encoding: utf8);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: _cardElevated,
          content: Text(
            'Đã tải bảng điểm: ${file.path}',
            style: const TextStyle(color: _textLight),
          ),
          action: SnackBarAction(
            label: 'Xem',
            textColor: _accentMint,
            onPressed: () =>
                _showCsvDialog(fileName: fileName, csvContent: csv),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      _showCsvDialog(fileName: fileName, csvContent: csv);
    }
  }

  void _showCsvDialog({required String fileName, required String csvContent}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardEmerald,
        title: Text(
          fileName,
          style: const TextStyle(color: _textLight, fontSize: 15),
        ),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: SelectableText(
              csvContent,
              style: const TextStyle(color: _textMuted, fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng', style: TextStyle(color: _accentMint)),
          ),
        ],
      ),
    );
  }

  String _formatTrangThaiSinhVien(String raw) {
    switch (raw) {
      case 'CanhBaoHocTap':
        return 'Cảnh báo học tập';
      case 'TamNgung':
        return 'Tạm ngừng';
      case 'TotNghiep':
        return 'Đã tốt nghiệp';
      case 'DangHoc':
      default:
        return 'Đang học';
    }
  }

  String _formatTrangThaiMon(String raw) {
    switch (raw) {
      case 'Dat':
        return 'Đạt';
      case 'RotMon':
        return 'Rớt môn';
      case 'MienGiam':
        return 'Miễn giảm';
      case 'DangHoc':
      default:
        return 'Đang học';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Container(
        color: _bgDarkEmerald,
        child: const Center(
          child: CircularProgressIndicator(color: _accentMint),
        ),
      );
    }

    if (_errorMessage != null) {
      return Container(
        color: _bgDarkEmerald,
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _cardEmerald,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _borderEmerald),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  color: _accentGold,
                  size: 36,
                ),
                const SizedBox(height: 10),
                Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: _textLight),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _fetchFromDatabase,
                  style: FilledButton.styleFrom(
                    backgroundColor: _accentMint,
                    foregroundColor: _bgDarkEmerald,
                  ),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Thử truy vấn lại'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final sv = _asMap(_studentData);
    final semSummary = _findSemesterSummary();
    final cumSummary = _findLatestSummary();

    final cpa = cumSummary['DiemCPA'] ?? semSummary['DiemCPA'] ?? 0;
    final gpa = semSummary['DiemGPA'] ?? 0;
    final tcTichLuy =
        cumSummary['SoTinChiTichLuy'] ?? semSummary['SoTinChiTichLuy'] ?? 0;
    final tcNo = semSummary['SoTinChiNo'] ?? 0;
    final xepLoai =
        (semSummary['XepLoaiHocLuc'] ??
                cumSummary['XepLoaiHocLuc'] ??
                'Chưa xếp loại')
            .toString();

    return Container(
      color: _bgDarkEmerald,
      child: RefreshIndicator(
        color: _accentMint,
        backgroundColor: _cardEmerald,
        onRefresh: _fetchFromDatabase,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildStudentCard(sv),
              if (_warningsData.isNotEmpty) ...[
                const SizedBox(height: 12),
                _buildWarningBanner(),
              ],
              const SizedBox(height: 14),
              _buildScoresGrid(
                cpa: cpa,
                gpa: gpa,
                tcTichLuy: tcTichLuy,
                tcNo: tcNo,
                xepLoai: xepLoai,
              ),
              const SizedBox(height: 14),
              _buildControlsCard(),
              const SizedBox(height: 14),
              _buildGradesSection(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWarningBanner() {
    final activeWarnings = _warningsData.where((item) {
      final w = _asMap(item);
      return w['DaXuLy'] == false || w['DaXuLy'] == 0 || w['DaXuLy'] == null;
    }).toList();

    final displayList = activeWarnings.isNotEmpty
        ? activeWarnings
        : _warningsData;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF4A1820),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF87171)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: Color(0xFFFCA5A5),
                size: 20,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'THÔNG BÁO CẢNH BÁO HỌC TẬP',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Color(0xFFFCA5A5),
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final item in displayList) ...[
            Builder(
              builder: (_) {
                final w = _asMap(item);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '• [HK ${w['MaHocKy'] ?? ''}] ${w['MucCanhBao'] ?? ''}: ${w['LyDo'] ?? ''}',
                    style: const TextStyle(
                      color: Color(0xFFFEE2E2),
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStudentCard(Map<String, dynamic> sv) {
    final rawStatus = (sv['TrangThaiHocTap'] ?? 'DangHoc').toString();
    final isWarning = rawStatus == 'CanhBaoHocTap';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardEmerald,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderEmerald),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final isWide = box.maxWidth >= 600;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                runAlignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(Icons.badge_rounded, color: _accentMint, size: 22),
                      SizedBox(width: 8),
                      Text(
                        'THÔNG TIN SINH VIÊN',
                        style: TextStyle(
                          color: _textLight,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilledButton.icon(
                        onPressed: _openNoticesPage,
                        style: FilledButton.styleFrom(
                          backgroundColor: _accentMint,
                          foregroundColor: _bgDarkEmerald,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(
                          Icons.notifications_active_outlined,
                          size: 17,
                        ),
                        label: const Text(
                          'Thông báo',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isWarning
                              ? const Color(0xFF5A1C24)
                              : _cardElevated,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isWarning
                                ? const Color(0xFFF87171)
                                : _accentMint,
                          ),
                        ),
                        child: Text(
                          _formatTrangThaiSinhVien(rawStatus),
                          style: TextStyle(
                            color: isWarning
                                ? const Color(0xFFFCA5A5)
                                : _accentMint,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: isWide ? 2 : 1,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 12,
                childAspectRatio: isWide ? 3.4 : 4.2,
                children: [
                  _InfoBox(
                    label: 'Mã sinh viên',
                    value: '${sv['MaSinhVien'] ?? ''}',
                  ),
                  _InfoBox(label: 'Họ và tên', value: '${sv['HoTen'] ?? ''}'),
                  _InfoBox(
                    label: 'Lớp hành chính',
                    value: '${sv['MaLopHanhChinh'] ?? ''}',
                  ),
                  _InfoBox(
                    label: 'Ngành học',
                    value: '${sv['TenNganh'] ?? ''}',
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildScoresGrid({
    required dynamic cpa,
    required dynamic gpa,
    required dynamic tcTichLuy,
    required dynamic tcNo,
    required String xepLoai,
  }) {
    String fmtNum(dynamic v) {
      if (v is num) return v.toStringAsFixed(2);
      final parsed = num.tryParse(v?.toString() ?? '');
      if (parsed != null) return parsed.toStringAsFixed(2);
      return '0.00';
    }

    return LayoutBuilder(
      builder: (context, box) {
        final cols = box.maxWidth >= 700 ? 4 : 2;
        return GridView.count(
          crossAxisCount: cols,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: cols == 4 ? 1.75 : 1.55,
          children: [
            _StatBox(
              title: 'Điểm tích lũy (CPA)',
              value: fmtNum(cpa),
              sub: 'Tích lũy: $tcTichLuy TC',
              color: _accentMint,
            ),
            _StatBox(
              title: 'Điểm kỳ (GPA)',
              value: fmtNum(gpa),
              sub: 'Kỳ ${_selectedSemester ?? '-'}',
              color: _accentGold,
            ),
            _StatBox(
              title: 'Tín chỉ nợ',
              value: '$tcNo TC',
              sub: 'Kỳ ${_selectedSemester ?? '-'}',
              color: (tcNo is num && tcNo > 0)
                  ? const Color(0xFFFCA5A5)
                  : _textLight,
            ),
            _StatBox(
              title: 'Xếp loại học lực',
              value: xepLoai,
              sub: 'Kỳ ${_selectedSemester ?? '-'}',
              color: _accentMint,
            ),
          ],
        );
      },
    );
  }

  Widget _buildControlsCard() {
    final codes = <String>{};
    for (final item in _semestersData) {
      final s = _asMap(item);
      if (s['MaHocKy'] != null) codes.add(s['MaHocKy'].toString());
    }
    for (final item in _gradesData) {
      final g = _asMap(item);
      if (g['MaHocKy'] != null) codes.add(g['MaHocKy'].toString());
    }

    final dropdownValue = codes.contains(_selectedSemester)
        ? _selectedSemester
        : (codes.isNotEmpty ? codes.first : null);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _cardEmerald,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderEmerald),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        runAlignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 10,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 6,
            children: [
              const Text(
                'Chọn học kỳ:',
                style: TextStyle(
                  color: _textLight,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: _cardElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _accentMint),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: dropdownValue,
                    dropdownColor: _cardElevated,
                    style: const TextStyle(
                      color: _textLight,
                      fontWeight: FontWeight.w600,
                    ),
                    iconEnabledColor: _accentMint,
                    items: [
                      for (final code in codes)
                        DropdownMenuItem<String>(
                          value: code,
                          child: Text('Học kỳ $code'),
                        ),
                    ],
                    onChanged: (val) => setState(() => _selectedSemester = val),
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              OutlinedButton.icon(
                onPressed: dropdownValue == null
                    ? null
                    : () => _exportTranscript(semesterCode: dropdownValue),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _textLight,
                  backgroundColor: _cardElevated,
                  side: const BorderSide(color: _accentMint),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.download_outlined, size: 18),
                label: Text('Tải bảng điểm kỳ ${dropdownValue ?? ''}'),
              ),
              FilledButton.icon(
                onPressed: () => _exportTranscript(semesterCode: null),
                style: FilledButton.styleFrom(
                  backgroundColor: _accentMint,
                  foregroundColor: _bgDarkEmerald,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.download_rounded, size: 18),
                label: const Text(
                  'Tải bảng điểm đầy đủ',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGradesSection() {
    final rows = <DataRow>[];
    for (final item in _gradesData) {
      final g = _asMap(item);
      if (_selectedSemester != null &&
          g['MaHocKy']?.toString() != _selectedSemester) {
        continue;
      }
      String f(dynamic v) => v == null ? '-' : v.toString();
      final rawStatus = (g['TrangThaiMon'] ?? 'DangHoc').toString();
      final isFailed = rawStatus == 'RotMon';
      final gkPct = g['TyLeGiuaKy'] ?? 30;
      final ckPct = g['TyLeCuoiKy'] ?? 70;

      rows.add(
        DataRow(
          cells: [
            DataCell(
              Text(
                f(g['MaMonHoc']),
                style: const TextStyle(color: _textLight, fontSize: 12.5),
              ),
            ),
            DataCell(
              Text(
                f(g['TenMonHoc']),
                style: const TextStyle(
                  color: _textLight,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ),
            DataCell(
              Text(
                f(g['SoTinChi']),
                style: const TextStyle(color: _textMuted, fontSize: 12.5),
              ),
            ),
            DataCell(
              Text(
                '$gkPct% / $ckPct%',
                style: const TextStyle(color: _textMuted, fontSize: 12),
              ),
            ),
            DataCell(
              Text(
                f(g['DiemGiuaKy']),
                style: const TextStyle(color: _textLight, fontSize: 12.5),
              ),
            ),
            DataCell(
              Text(
                f(g['DiemCuoiKy']),
                style: const TextStyle(color: _textLight, fontSize: 12.5),
              ),
            ),
            DataCell(
              Text(
                f(g['DiemTongKet']),
                style: TextStyle(
                  color: isFailed ? const Color(0xFFFCA5A5) : _accentMint,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
            DataCell(
              Text(
                f(g['DiemChu']),
                style: TextStyle(
                  color: isFailed ? const Color(0xFFFCA5A5) : _accentGold,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
            DataCell(
              Text(
                f(g['DiemHe4']),
                style: const TextStyle(color: _textLight, fontSize: 12.5),
              ),
            ),
            DataCell(
              Text(
                _formatTrangThaiMon(rawStatus),
                style: TextStyle(
                  color: isFailed ? const Color(0xFFFCA5A5) : _accentMint,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Text(
            'BẢNG ĐIỂM HỌC KỲ ${_selectedSemester ?? ''}',
            style: const TextStyle(
              color: _textLight,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ),
        const SizedBox(height: 6),
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                'Không có môn học nào trong học kỳ này.',
                style: TextStyle(color: _textMuted),
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                  child: DataTable(
                    columnSpacing: 16,
                    horizontalMargin: 12,
                    headingRowColor: WidgetStateProperty.all(_cardElevated),
                    dataRowColor: WidgetStateProperty.resolveWith(
                      (_) => _cardEmerald.withValues(alpha: 0.75),
                    ),
                    border: TableBorder.all(color: _borderEmerald, width: 0.8),
                    columns: const [
                      DataColumn(
                        label: Text(
                          'Mã MH',
                          style: TextStyle(
                            color: _textLight,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'Tên môn học',
                          style: TextStyle(
                            color: _textLight,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'TC',
                          style: TextStyle(
                            color: _textLight,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'Tỷ lệ (GK/CK)',
                          style: TextStyle(
                            color: _textLight,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'Giữa kỳ',
                          style: TextStyle(
                            color: _textLight,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'Cuối kỳ',
                          style: TextStyle(
                            color: _textLight,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'Tổng kết',
                          style: TextStyle(
                            color: _textLight,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'Điểm chữ',
                          style: TextStyle(
                            color: _textLight,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'Hệ 4',
                          style: TextStyle(
                            color: _textLight,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'Trạng thái',
                          style: TextStyle(
                            color: _textLight,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                    rows: rows,
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class _InfoBox extends StatelessWidget {
  const _InfoBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _StudentHomePageState._cardElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _StudentHomePageState._borderEmerald),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _StudentHomePageState._textMuted,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 2),
          Flexible(
            child: Text(
              value.isEmpty ? '-' : value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _StudentHomePageState._textLight,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.title,
    required this.value,
    required this.sub,
    required this.color,
  });

  final String title;
  final String value;
  final String sub;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _StudentHomePageState._cardEmerald,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _StudentHomePageState._borderEmerald),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _StudentHomePageState._textMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _StudentHomePageState._textMuted,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
