import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';

class ChamDiemPage extends StatefulWidget {
  final String apiBase;

  const ChamDiemPage({
    super.key,
    this.apiBase = 'https://dacn-onwe.onrender.com/api',
  });

  @override
  State<ChamDiemPage> createState() => _ChamDiemPageState();
}

class _ChamDiemPageState extends State<ChamDiemPage> {
  static const Color _cardSurface = Color(0xFFFCFDFC);
  static const Color _cardBorder = Color(0xFFC6E3D5);
  static const Color _forestText = Color(0xFF0F382A);
  static const Color _primaryGreen = Color(0xFF1F7A5C);

  bool _loadingCourses = true;
  bool _loadingDetail = false;
  bool _savingGrades = false;
  bool _importingExcel = false;
  String? _error;

  List _courses = [];
  String? _selectedCourseCode;
  List _students = [];

  final Map<String, TextEditingController> _gkCtrls = {};
  final Map<String, TextEditingController> _ckCtrls = {};

  @override
  void initState() {
    super.initState();
    _loadCourses();
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  void _disposeControllers() {
    for (final c in _gkCtrls.values) {
      c.dispose();
    }
    for (final c in _ckCtrls.values) {
      c.dispose();
    }
    _gkCtrls.clear();
    _ckCtrls.clear();
  }

  Map _toMap(dynamic raw) {
    if (raw is Map) return raw;
    return {};
  }

  List _toMapList(dynamic raw) {
    if (raw is! List) return [];
    final out = [];
    for (final item in raw) {
      if (item is Map) {
        out.add(item);
      }
    }
    return out;
  }

  String _courseCodeOf(Map c) {
    final val = c['MaLopHocPhan'] ?? c['maLopHocPhan'] ?? '';
    return val.toString();
  }

  Map get _activeCourse {
    for (final raw in _courses) {
      final c = _toMap(raw);
      if (_courseCodeOf(c) == _selectedCourseCode) {
        return c;
      }
    }
    return _courses.isNotEmpty ? _toMap(_courses.first) : {};
  }

  String _formatSchedule(Map c) {
    final lichHoc = (c['LichHoc'] ?? c['lichHoc'] ?? '').toString().trim();
    final phong = (c['PhongHoc'] ?? c['phongHoc'] ?? '').toString().trim();
    final thu = c['ThuTrongTuan'] ?? c['thuTrongTuan'];
    final tietBatDau = c['TietBatDau'] ?? c['tietBatDau'];
    final soTiet = c['SoTiet'] ?? c['soTiet'];

    final parts = [];
    if (lichHoc.isNotEmpty) {
      parts.add(lichHoc);
    } else if (thu != null || tietBatDau != null) {
      final thuLabel = thu != null ? 'Thứ $thu' : '';
      final tietLabel = tietBatDau != null
          ? 'Tiết $tietBatDau${soTiet != null ? ' ($soTiet tiết)' : ''}'
          : '';
      final combined = [
        for (final x in [thuLabel, tietLabel])
          if (x.isNotEmpty) x,
      ].join(' • ');
      if (combined.isNotEmpty) {
        parts.add(combined);
      }
    }
    if (phong.isNotEmpty) {
      parts.add('Phòng $phong');
    }
    return parts.isEmpty ? 'Chưa cập nhật lịch học' : parts.join(' | ');
  }

  Future<void> _loadCourses() async {
    final code = (AuthSession.instance.userCode ?? '').trim();
    if (code.isEmpty) {
      setState(() {
        _loadingCourses = false;
        _error = 'Không tìm thấy mã giảng viên trong phiên đăng nhập.';
      });
      return;
    }

    setState(() {
      _loadingCourses = true;
      _error = null;
    });

    try {
      final res = await http
          .get(Uri.parse('${widget.apiBase}/giang-vien/$code/lop-hoc-phan'))
          .timeout(const Duration(seconds: 10));
      final body = _toMap(jsonDecode(res.body));

      if (!mounted) return;
      final rawCourses = body['courses'] ?? body['data'] ?? body['lopHocPhan'];
      if (res.statusCode == 200 &&
          (body['success'] == true || rawCourses is List)) {
        final list = _toMapList(rawCourses);
        var matchedExisting = false;
        for (final raw in list) {
          if (_courseCodeOf(_toMap(raw)) == _selectedCourseCode) {
            matchedExisting = true;
            break;
          }
        }
        final nextCode = list.isNotEmpty
            ? (matchedExisting
                  ? _selectedCourseCode
                  : _courseCodeOf(_toMap(list.first)))
            : null;

        setState(() {
          _courses = list;
          _selectedCourseCode = nextCode;
          _loadingCourses = false;
        });

        if (nextCode != null && nextCode.isNotEmpty) {
          await _loadCourseDetail(nextCode);
        }
      } else {
        setState(() {
          _error =
              body['message']?.toString() ??
              'Không tải được danh sách lớp dạy.';
          _loadingCourses = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Lỗi tải lớp học phần: $e';
        _loadingCourses = false;
      });
    }
  }

  Future<void> _loadCourseDetail(String maLopHocPhan) async {
    setState(() => _loadingDetail = true);
    try {
      final gvCode = (AuthSession.instance.userCode ?? '').trim();
      final queryGv = gvCode.isNotEmpty
          ? '?maGiangVien=${Uri.encodeComponent(gvCode)}'
          : '';
      final uri = Uri.parse(
        '${widget.apiBase}/giang-vien/lop-hoc-phan/$maLopHocPhan/chi-tiet$queryGv',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      final body = _toMap(jsonDecode(res.body));

      if (!mounted) return;
      final rawStudents = body['students'] ?? body['sinhVien'] ?? body['data'];
      if (res.statusCode == 200 &&
          (body['success'] == true || rawStudents is List)) {
        final students = _toMapList(rawStudents);

        _disposeControllers();
        for (final raw in students) {
          final s = _toMap(raw);
          final mssv = (s['MaSinhVien'] ?? s['maSinhVien'] ?? '').toString();
          if (mssv.isEmpty) continue;
          _gkCtrls[mssv] = TextEditingController(
            text: (s['DiemGiuaKy'] ?? '').toString() == 'null'
                ? ''
                : (s['DiemGiuaKy'] ?? '').toString(),
          );
          _ckCtrls[mssv] = TextEditingController(
            text: (s['DiemCuoiKy'] ?? '').toString() == 'null'
                ? ''
                : (s['DiemCuoiKy'] ?? '').toString(),
          );
        }

        setState(() {
          _students = students;
          _loadingDetail = false;
        });
      } else {
        setState(() => _loadingDetail = false);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingDetail = false);
    }
  }

  Future<void> _saveGrades() async {
    final code = _selectedCourseCode;
    if (code == null || code.isEmpty) return;

    setState(() => _savingGrades = true);
    try {
      final gvCode = (AuthSession.instance.userCode ?? '').trim();
      final grades = [];
      for (final raw in _students) {
        final s = _toMap(raw);
        final mssv = (s['MaSinhVien'] ?? s['maSinhVien'] ?? '').toString();
        if (mssv.isEmpty) continue;
        grades.add({
          'MaSinhVien': mssv,
          'DiemGiuaKy': _gkCtrls[mssv]?.text.trim() ?? '',
          'DiemCuoiKy': _ckCtrls[mssv]?.text.trim() ?? '',
        });
      }

      final res = await http
          .post(
            Uri.parse(
              '${widget.apiBase}/giang-vien/lop-hoc-phan/$code/cham-diem',
            ),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'maGiangVien': gvCode, 'grades': grades}),
          )
          .timeout(const Duration(seconds: 10));
      final body = _toMap(jsonDecode(res.body));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            body['message']?.toString() ?? 'Đã cập nhật điểm sinh viên.',
          ),
        ),
      );
      await _loadCourseDetail(code);
    } finally {
      if (mounted) setState(() => _savingGrades = false);
    }
  }

  Future<void> _importExcelGrades() async {
    final code = _selectedCourseCode;
    if (code == null || code.isEmpty) return;

    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['xlsx', 'xls', 'csv'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;

    final file = picked.files.first;
    setState(() => _importingExcel = true);

    try {
      final gvCode = (AuthSession.instance.userCode ?? '').trim();
      final endpoint =
          '${widget.apiBase}/giang-vien/lop-hoc-phan/$code/cham-diem/import-excel';

      final request = http.MultipartRequest('POST', Uri.parse(endpoint));
      if (gvCode.isNotEmpty) {
        request.fields['maGiangVien'] = gvCode;
      }

      if (file.bytes != null) {
        request.files.add(
          http.MultipartFile.fromBytes(
            'file',
            file.bytes!,
            filename: file.name,
          ),
        );
      } else if (file.path != null) {
        request.files.add(
          await http.MultipartFile.fromPath('file', file.path!),
        );
      }

      final streamed = await request.send().timeout(
        const Duration(seconds: 15),
      );
      final respStr = await streamed.stream.bytesToString();
      final trimmed = respStr.trimLeft();

      Map body = {};
      if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
        body = _toMap(jsonDecode(trimmed));
      } else {
        body = {
          'message':
              'Server trả về HTML (HTTP ${streamed.statusCode}). Kiểm tra đường dẫn API: $endpoint',
        };
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            body['message']?.toString() ??
                (streamed.statusCode == 200
                    ? 'Import Excel thành công.'
                    : 'Import Excel thất bại (HTTP ${streamed.statusCode}).'),
          ),
        ),
      );
      if (streamed.statusCode == 200) {
        await _loadCourseDetail(code);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Lỗi khi import Excel: $e')));
    } finally {
      if (mounted) setState(() => _importingExcel = false);
    }
  }

  List<DropdownMenuItem<String>> _buildCourseDropdownItems() {
    final items = <DropdownMenuItem<String>>[];
    for (final raw in _courses) {
      final c = _toMap(raw);
      final val = _courseCodeOf(c);
      if (val.isEmpty) continue;
      final maMon = (c['MaMonHoc'] ?? '').toString();
      final tenMon = (c['TenMonHoc'] ?? '').toString();
      final lopHc = (c['MaLopHanhChinh'] ?? 'Lớp SV').toString();
      final hocKy = (c['MaHocKy'] ?? '').toString();
      items.add(
        DropdownMenuItem<String>(
          value: val,
          child: Text(
            '$maMon - $tenMon ($val • $lopHc • HK $hocKy)',
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }
    return items;
  }

  Widget _buildCourseHeaderCard(
    Map course,
    List<DropdownMenuItem<String>> courseItems,
    String? validSelectedValue,
  ) {
    return Card(
      color: _cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: _cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: validSelectedValue,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Lớp học phần / Môn học đang dạy',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: courseItems,
                    onChanged: (val) async {
                      if (val != null && val.isNotEmpty) {
                        setState(() {
                          _selectedCourseCode = val;
                        });
                        await _loadCourseDetail(val);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: _loadCourses,
                  tooltip: 'Tải lại',
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F9F5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _cardBorder),
              ),
              child: Text(
                'Môn: ${course['MaMonHoc'] ?? '-'} - ${course['TenMonHoc'] ?? '-'} (${course['SoTinChi'] ?? '-'} TC)\nLớp: ${course['MaLopHanhChinh'] ?? '-'} • Sĩ số: ${_students.length}\nLịch: ${_formatSchedule(course)}\nTrọng số GK/CK: ${course['TyLeGiuaKyApDung'] ?? 30}% / ${course['TyLeCuoiKyApDung'] ?? 70}%',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: _forestText,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget bodyContent;
    if (_loadingCourses) {
      bodyContent = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      bodyContent = Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadCourses,
                child: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
    } else if (_courses.isEmpty) {
      bodyContent = Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Giảng viên chưa được phân công lớp học phần nào.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _loadCourses,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Tải lại danh sách lớp'),
              ),
            ],
          ),
        ),
      );
    } else {
      final course = _activeCourse;
      final courseItems = _buildCourseDropdownItems();
      final validSelectedValue =
          courseItems.any((item) => item.value == _selectedCourseCode)
          ? _selectedCourseCode
          : (courseItems.isNotEmpty ? courseItems.first.value : null);

      bodyContent = LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 850;
          final gradesContent = _loadingDetail
              ? const Center(child: CircularProgressIndicator())
              : _buildGradesTab();

          if (isWide) {
            return Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 360,
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          _buildCourseHeaderCard(
                            course,
                            courseItems,
                            validSelectedValue,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: gradesContent),
                ],
              ),
            );
          }

          return Column(
            children: [
              const SizedBox(height: 10),
              _buildCourseHeaderCard(course, courseItems, validSelectedValue),
              const SizedBox(height: 8),
              Expanded(child: gradesContent),
            ],
          );
        },
      );
    }

    return ColoredBox(
      color: const Color(0xFFF2F9F5),
      child: Material(type: MaterialType.transparency, child: bodyContent),
    );
  }

  Widget _buildGradesToolbarCard() {
    return Card(
      color: _cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: _cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.end,
          children: [
            OutlinedButton.icon(
              onPressed: _importingExcel ? null : _importExcelGrades,
              icon: const Icon(Icons.upload_file_rounded, size: 18),
              label: Text(
                _importingExcel ? 'Đang tải...' : 'Import Excel bảng điểm',
              ),
            ),
            FilledButton.icon(
              onPressed: _savingGrades ? null : _saveGrades,
              style: FilledButton.styleFrom(
                backgroundColor: _primaryGreen,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.save_rounded, size: 18),
              label: Text(_savingGrades ? 'Đang lưu...' : 'Lưu điểm môn học'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGradesTab() {
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _buildGradesToolbarCard(),
        const SizedBox(height: 10),
        for (final rawStudent in _students) ...[
          Builder(
            builder: (_) {
              final s = _toMap(rawStudent);
              final mssv = (s['MaSinhVien'] ?? s['maSinhVien'] ?? '')
                  .toString();
              final hoTen = (s['HoTenSinhVien'] ?? s['HoTen'] ?? '').toString();
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                color: _cardSurface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: _cardBorder),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$hoTen ($mssv)',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: _forestText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tổng kết: ${s['DiemTongKet'] ?? '-'} | Điểm chữ: ${s['DiemChu'] ?? '-'} | Hệ 4: ${s['DiemHe4'] ?? '-'} | Trạng thái: ${s['TrangThaiMon'] ?? 'DangHoc'}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _gkCtrls[mssv],
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Điểm giữa kỳ (0-10)',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _ckCtrls[mssv],
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Điểm cuối kỳ (0-10)',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}
