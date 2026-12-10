import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart' as xl;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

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

  List _filterGradesBySemester(String? semesterCode) {
    final result = [];
    for (final item in _gradesData) {
      final g = _asMap(item);
      if (semesterCode != null && g['MaHocKy']?.toString() != semesterCode) {
        continue;
      }
      result.add(g);
    }
    return result;
  }

  Future<void> _exportTranscript({String? semesterCode}) async {
    final format = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: _cardEmerald,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Chọn định dạng tải xuống',
                style: TextStyle(
                  color: _textLight,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(
                  Icons.table_chart_rounded,
                  color: _accentMint,
                ),
                title: const Text(
                  'Xuất file Excel (.xlsx)',
                  style: TextStyle(color: _textLight),
                ),
                subtitle: const Text(
                  'Dễ dàng chỉnh sửa và tính toán',
                  style: TextStyle(color: _textMuted, fontSize: 12),
                ),
                onTap: () => Navigator.pop(ctx, 'excel'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.picture_as_pdf_rounded,
                  color: _accentGold,
                ),
                title: const Text(
                  'Xuất file PDF (.pdf)',
                  style: TextStyle(color: _textLight),
                ),
                subtitle: const Text(
                  'Định dạng chuẩn để in ấn, nộp hồ sơ',
                  style: TextStyle(color: _textMuted, fontSize: 12),
                ),
                onTap: () => Navigator.pop(ctx, 'pdf'),
              ),
            ],
          ),
        ),
      ),
    );

    if (format == null) return;

    final sv = _asMap(_studentData);
    final mssv = (sv['MaSinhVien'] ?? AuthSession.instance.userCode ?? 'SV')
        .toString();
    final baseName = semesterCode == null
        ? 'BangDiem_DayDu_$mssv'
        : 'BangDiem_HK_${semesterCode}_$mssv';

    final filteredGrades = _filterGradesBySemester(semesterCode);

    if (format == 'excel') {
      await _generateAndSaveExcel(
        sv: sv,
        grades: filteredGrades,
        fileName: '$baseName.xlsx',
        semesterCode: semesterCode,
      );
    } else if (format == 'pdf') {
      await _generateAndSavePdf(
        sv: sv,
        grades: filteredGrades,
        fileName: '$baseName.pdf',
        semesterCode: semesterCode,
      );
    }
  }

  Future<void> _generateAndSaveExcel({
    required Map<String, dynamic> sv,
    required List grades,
    required String fileName,
    String? semesterCode,
  }) async {
    final excel = xl.Excel.createExcel();
    final sheet = excel['BangDiem'];
    excel.setDefaultSheet('BangDiem');

    sheet.appendRow([xl.TextCellValue('BẢNG ĐIỂM HỌC TẬP SINH VIÊN')]);
    sheet.appendRow([
      xl.TextCellValue('MSSV: ${sv['MaSinhVien'] ?? ''}'),
      xl.TextCellValue('Họ tên: ${sv['HoTen'] ?? ''}'),
      xl.TextCellValue('Lớp: ${sv['MaLopHanhChinh'] ?? ''}'),
    ]);
    sheet.appendRow([
      xl.TextCellValue('Ngành: ${sv['TenNganh'] ?? ''}'),
      xl.TextCellValue(
        semesterCode == null ? 'Phạm vi: Toàn khóa' : 'Học kỳ: $semesterCode',
      ),
    ]);
    sheet.appendRow([]);

    final headers = [
      'Học kỳ',
      'Mã MH',
      'Tên môn học',
      'Số TC',
      'Tỷ lệ (GK/CK)',
      'Giữa kỳ',
      'Cuối kỳ',
      'Tổng kết',
      'Điểm chữ',
      'Hệ 4',
      'Trạng thái',
    ];
    sheet.appendRow(headers.map((h) => xl.TextCellValue(h)).toList());

    for (final item in grades) {
      final g = _asMap(item);
      final gkPct = g['TyLeGiuaKy'] ?? 30;
      final ckPct = g['TyLeCuoiKy'] ?? 70;
      sheet.appendRow([
        xl.TextCellValue('${g['MaHocKy'] ?? ''}'),
        xl.TextCellValue('${g['MaMonHoc'] ?? ''}'),
        xl.TextCellValue('${g['TenMonHoc'] ?? ''}'),
        xl.IntCellValue(int.tryParse('${g['SoTinChi'] ?? 0}') ?? 0),
        xl.TextCellValue('$gkPct% / $ckPct%'),
        xl.TextCellValue('${g['DiemGiuaKy'] ?? '-'}'),
        xl.TextCellValue('${g['DiemCuoiKy'] ?? '-'}'),
        xl.TextCellValue('${g['DiemTongKet'] ?? '-'}'),
        xl.TextCellValue('${g['DiemChu'] ?? '-'}'),
        xl.TextCellValue('${g['DiemHe4'] ?? '-'}'),
        xl.TextCellValue(
          _formatTrangThaiMon((g['TrangThaiMon'] ?? 'DangHoc').toString()),
        ),
      ]);
    }

    final fileBytes = excel.save();
    if (fileBytes == null) return;

    await Printing.sharePdf(
      bytes: Uint8List.fromList(fileBytes),
      filename: fileName,
    );
  }

  Future<void> _generateAndSavePdf({
    required Map<String, dynamic> sv,
    required List grades,
    required String fileName,
    String? semesterCode,
  }) async {
    final pdf = pw.Document();

    final fontRegular = await PdfGoogleFonts.robotoRegular();
    final fontBold = await PdfGoogleFonts.robotoBold();

    final tableData = [];
    for (final item in grades) {
      final g = _asMap(item);
      final gkPct = g['TyLeGiuaKy'] ?? 30;
      final ckPct = g['TyLeCuoiKy'] ?? 70;
      tableData.add([
        '${g['MaHocKy'] ?? '-'}',
        '${g['MaMonHoc'] ?? '-'}',
        '${g['TenMonHoc'] ?? '-'}',
        '${g['SoTinChi'] ?? '-'}',
        '$gkPct/$ckPct',
        '${g['DiemGiuaKy'] ?? '-'}',
        '${g['DiemCuoiKy'] ?? '-'}',
        '${g['DiemTongKet'] ?? '-'}',
        '${g['DiemChu'] ?? '-'}',
        '${g['DiemHe4'] ?? '-'}',
        _formatTrangThaiMon((g['TrangThaiMon'] ?? 'DangHoc').toString()),
      ]);
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        theme: pw.ThemeData.withFont(base: fontRegular, bold: fontBold),
        build: (context) => [
          pw.Center(
            child: pw.Text(
              'BẢNG KẾT QUẢ HỌC TẬP',
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 12),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Mã sinh viên: ${sv['MaSinhVien'] ?? '-'}'),
                  pw.Text('Họ và tên: ${sv['HoTen'] ?? '-'}'),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Lớp hành chính: ${sv['MaLopHanhChinh'] ?? '-'}'),
                  pw.Text('Ngành học: ${sv['TenNganh'] ?? '-'}'),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    semesterCode == null
                        ? 'Phạm vi: Toàn khóa'
                        : 'Học kỳ: $semesterCode',
                  ),
                  pw.Text(
                    'Ngày xuất: ${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}',
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            headers: [
              'HK',
              'Mã MH',
              'Tên môn học',
              'TC',
              'Tỷ lệ',
              'GK',
              'CK',
              'TK',
              'Chữ',
              'Hệ 4',
              'Trạng thái',
            ],
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
              fontSize: 9.5,
            ),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(0xFF14362B),
            ),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignment: pw.Alignment.center,
            cellAlignments: {2: pw.Alignment.centerLeft},
            data: tableData.cast<List<dynamic>>(),
          ),
        ],
      ),
    );

    final bytes = await pdf.save();
    await Printing.sharePdf(bytes: bytes, filename: fileName);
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
    final activeWarnings = [];
    for (final item in _warningsData) {
      final w = _asMap(item);
      if (w['DaXuLy'] == false || w['DaXuLy'] == 0 || w['DaXuLy'] == null) {
        activeWarnings.add(w);
      }
    }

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
