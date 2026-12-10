import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';

class DiemDanhPage extends StatefulWidget {
  final String apiBase;

  const DiemDanhPage({
    super.key,
    this.apiBase = 'https://dacn-onwe.onrender.com/api',
  });

  @override
  State<DiemDanhPage> createState() => _DiemDanhPageState();
}

class _DiemDanhPageState extends State<DiemDanhPage> {
  static const Color _cardSurface = Color(0xFFFCFDFC);
  static const Color _cardBorder = Color(0xFFC6E3D5);
  static const Color _forestText = Color(0xFF0F382A);
  static const Color _primaryGreen = Color(0xFF1F7A5C);
  static const Set<String> _imageExts = {'png', 'jpg', 'jpeg', 'webp', 'gif'};

  bool _loadingCourses = true;
  bool _loadingDetail = false;
  bool _loadingLeaveRequests = false;
  bool _savingAttendance = false;
  bool _importingExcel = false;
  String? _error;

  List _courses = [];
  String? _selectedCourseCode;
  String _ngayHoc = DateTime.now().toIso8601String().slice(0, 10);
  bool _userPickedDate = false;
  final _noiDungBuoiCtrl = TextEditingController();

  List _students = [];
  List _sessions = [];
  List _leaveRequests = [];

  final Map<String, String> _attendanceStatus = {};
  final Map<String, TextEditingController> _attendanceNoteCtrls = {};

  @override
  void initState() {
    super.initState();
    _loadCourses();
  }

  @override
  void dispose() {
    _noiDungBuoiCtrl.dispose();
    _disposeControllers();
    super.dispose();
  }

  void _disposeControllers() {
    for (final c in _attendanceNoteCtrls.values) {
      c.dispose();
    }
    _attendanceNoteCtrls.clear();
  }

  String get _serverOrigin {
    final base = widget.apiBase.trim();
    if (base.endsWith('/api')) {
      return base.substring(0, base.length - 4);
    }
    final idx = base.indexOf('/api');
    if (idx > 0) {
      return base.substring(0, idx);
    }
    return base;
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

  String _fileExtension(String? nameOrUrl) {
    if (nameOrUrl == null || nameOrUrl.trim().isEmpty) return '';
    final clean = nameOrUrl.split('?').first.split('#').first;
    if (!clean.contains('.')) return '';
    return clean.split('.').last.toLowerCase();
  }

  bool _isImageFileName(String? name) {
    final ext = _fileExtension(name);
    return _imageExts.contains(ext);
  }

  bool _isPdfFileName(String? name) {
    return _fileExtension(name) == 'pdf';
  }

  String? _buildFileUrl(String? minhChungUrl) {
    if (minhChungUrl == null || minhChungUrl.trim().isEmpty) return null;
    final trimmed = minhChungUrl.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final normalized = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '$_serverOrigin$normalized';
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

  String _statusLabel(String raw) {
    switch (raw) {
      case 'CoMat':
        return 'Có mặt';
      case 'DiTre':
        return 'Đi trễ';
      case 'VangCoPhep':
        return 'Vắng CP';
      case 'VangKhongPhep':
        return 'Vắng KP';
      default:
        return 'Chưa ĐD';
    }
  }

  Color _statusTextColor(String raw) {
    switch (raw) {
      case 'CoMat':
        return const Color(0xFF065F46);
      case 'DiTre':
        return const Color(0xFF92400E);
      case 'VangCoPhep':
        return const Color(0xFF1E40AF);
      case 'VangKhongPhep':
        return const Color(0xFF9B1C1C);
      default:
        return const Color(0xFF475569);
    }
  }

  Color _statusBgColor(String raw) {
    switch (raw) {
      case 'CoMat':
        return const Color(0xFFD1FAE5);
      case 'DiTre':
        return const Color(0xFFFEF3C7);
      case 'VangCoPhep':
        return const Color(0xFFDBEAFE);
      case 'VangKhongPhep':
        return const Color(0xFFFDE8E8);
      default:
        return const Color(0xFFF1F5F9);
    }
  }

  String _leaveStatusLabel(String raw) {
    switch (raw) {
      case 'DaDuyet':
        return 'Đã duyệt';
      case 'TuChoi':
        return 'Từ chối';
      default:
        return 'Chờ duyệt';
    }
  }

  void _showImagePreviewDialog(String imageUrl, String title) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _forestText,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close_rounded),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 420),
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return const SizedBox(
                      height: 180,
                      child: Center(child: CircularProgressIndicator()),
                    );
                  },
                  errorBuilder: (_, __, ___) => const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Không tải được ảnh minh chứng.'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAttachmentInfoDialog(
    String fileUrl,
    String title, {
    required bool isPdf,
  }) {
    final fileName = fileUrl.split('/').last.split('?').first;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          children: [
            Icon(
              isPdf ? Icons.picture_as_pdf_rounded : Icons.attach_file_rounded,
              color: isPdf ? const Color(0xFFB91C1C) : _primaryGreen,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: _forestText,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tệp: ${fileName.isNotEmpty ? fileName : title}',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: _forestText,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 8),
            SelectableText(
              fileUrl,
              style: const TextStyle(fontSize: 12, color: Colors.black87),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  Widget _buildProofWidget({
    required String? minhChungUrl,
    required String? fullMinhChungUrl,
    required String title,
  }) {
    if (fullMinhChungUrl == null) return const SizedBox.shrink();

    if (_isImageFileName(minhChungUrl) || _isImageFileName(fullMinhChungUrl)) {
      return GestureDetector(
        onTap: () => _showImagePreviewDialog(fullMinhChungUrl, title),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                fullMinhChungUrl,
                height: 76,
                width: 76,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  height: 76,
                  width: 76,
                  color: const Color(0xFFF1F5F9),
                  alignment: Alignment.center,
                  child: const Icon(Icons.broken_image_outlined, size: 22),
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Ảnh minh chứng • Chạm để phóng to',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  color: _primaryGreen,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final isPdf =
        _isPdfFileName(minhChungUrl) || _isPdfFileName(fullMinhChungUrl);
    final rawLabel = minhChungUrl?.split('/').last.split('?').first ?? '';
    final displayName = rawLabel.isNotEmpty
        ? rawLabel
        : (isPdf ? 'Minh chứng PDF' : 'Tệp minh chứng');

    return InkWell(
      onTap: () =>
          _showAttachmentInfoDialog(fullMinhChungUrl, title, isPdf: isPdf),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
          color: isPdf ? const Color(0xFFFEF2F2) : const Color(0xFFF2F9F5),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isPdf ? const Color(0xFFFECACA) : _cardBorder,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isPdf ? Icons.picture_as_pdf_rounded : Icons.attach_file_rounded,
              size: 18,
              color: isPdf ? const Color(0xFFB91C1C) : _primaryGreen,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                isPdf ? 'PDF: $displayName' : 'File: $displayName',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: isPdf ? const Color(0xFF991B1B) : _forestText,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.open_in_new_rounded,
              size: 15,
              color: isPdf ? const Color(0xFFB91C1C) : _primaryGreen,
            ),
          ],
        ),
      ),
    );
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
          await Future.wait([
            _loadCourseDetail(nextCode),
            _loadLeaveRequests(nextCode),
          ]);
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

  Future<void> _loadLeaveRequests(String? maLopHocPhan) async {
    final gvCode = (AuthSession.instance.userCode ?? '').trim();
    if (gvCode.isEmpty) return;

    if (mounted) {
      setState(() => _loadingLeaveRequests = true);
    }

    try {
      final queryLhp = (maLopHocPhan != null && maLopHocPhan.isNotEmpty)
          ? '?maLopHocPhan=${Uri.encodeComponent(maLopHocPhan)}'
          : '';
      final uri = Uri.parse(
        '${widget.apiBase}/don-nghi-hoc/giang-vien/${Uri.encodeComponent(gvCode)}$queryLhp',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      final body = _toMap(jsonDecode(res.body));
      if (!mounted) return;
      if (res.statusCode == 200 && body['success'] == true) {
        setState(() {
          _leaveRequests = _toMapList(body['data']);
          _loadingLeaveRequests = false;
        });
      } else {
        setState(() => _loadingLeaveRequests = false);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _loadingLeaveRequests = false);
      }
    }
  }

  Future<void> _reviewLeaveRequest(Map don, String trangThaiDuyet) async {
    final maDon = don['MaDon'];
    if (maDon == null) return;

    final gvCode = (AuthSession.instance.userCode ?? '').trim();
    try {
      final res = await http
          .patch(
            Uri.parse('${widget.apiBase}/don-nghi-hoc/$maDon/duyet'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'trangThaiDuyet': trangThaiDuyet,
              'nguoiDuyet': gvCode,
            }),
          )
          .timeout(const Duration(seconds: 10));
      final body = _toMap(jsonDecode(res.body));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            body['message']?.toString() ?? 'Đã cập nhật trạng thái đơn.',
          ),
        ),
      );
      if (res.statusCode == 200 && body['success'] == true) {
        await _loadLeaveRequests(_selectedCourseCode);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Lỗi duyệt đơn: $e')));
    }
  }

  Future<void> _loadCourseDetail(
    String maLopHocPhan, {
    bool syncLatestSessionIfNeeded = true,
  }) async {
    setState(() => _loadingDetail = true);
    try {
      final gvCode = (AuthSession.instance.userCode ?? '').trim();
      final queryGv = gvCode.isNotEmpty
          ? '&maGiangVien=${Uri.encodeComponent(gvCode)}'
          : '';
      final uri = Uri.parse(
        '${widget.apiBase}/giang-vien/lop-hoc-phan/$maLopHocPhan/chi-tiet?ngayHoc=${Uri.encodeComponent(_ngayHoc)}$queryGv',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      final body = _toMap(jsonDecode(res.body));

      if (!mounted) return;
      final rawStudents = body['students'] ?? body['sinhVien'] ?? body['data'];
      final rawSessions = body['sessions'] ?? body['buoiHoc'] ?? [];
      if (res.statusCode == 200 &&
          (body['success'] == true || rawStudents is List)) {
        final students = _toMapList(rawStudents);
        final sessions = _toMapList(rawSessions);

        if (syncLatestSessionIfNeeded &&
            !_userPickedDate &&
            sessions.isNotEmpty) {
          final hasSelected = sessions.any(
            (raw) =>
                (_toMap(raw)['NgayHoc'] ?? '').toString().slice(0, 10) ==
                _ngayHoc,
          );
          if (!hasSelected) {
            final latestDate = (_toMap(sessions.last)['NgayHoc'] ?? '')
                .toString()
                .slice(0, 10);
            if (latestDate.isNotEmpty && latestDate != _ngayHoc) {
              _ngayHoc = latestDate;
              await _loadCourseDetail(
                maLopHocPhan,
                syncLatestSessionIfNeeded: false,
              );
              return;
            }
          }
        }

        _disposeControllers();
        _attendanceStatus.clear();

        String matchedNoiDung = '';
        for (final rawSess in sessions) {
          final sess = _toMap(rawSess);
          if ((sess['NgayHoc'] ?? '').toString().slice(0, 10) == _ngayHoc) {
            matchedNoiDung = (sess['NoiDungBuoi'] ?? '').toString();
            break;
          }
        }
        _noiDungBuoiCtrl.text = matchedNoiDung == 'null' ? '' : matchedNoiDung;

        for (final raw in students) {
          final s = _toMap(raw);
          final mssv = (s['MaSinhVien'] ?? s['maSinhVien'] ?? '').toString();
          if (mssv.isEmpty) continue;
          final rawDayStatus = (s['TrangThaiNgayChon'] ?? s['TrangThai'] ?? '')
              .toString();
          _attendanceStatus[mssv] =
              (rawDayStatus.isEmpty || rawDayStatus == 'null')
              ? 'CoMat'
              : rawDayStatus;
          final noteStr = (s['GhiChuNgayChon'] ?? s['GhiChu'] ?? '').toString();
          _attendanceNoteCtrls[mssv] = TextEditingController(
            text: noteStr == 'null' ? '' : noteStr,
          );
        }

        setState(() {
          _students = students;
          _sessions = sessions;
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

  Future<void> _pickDate() async {
    final initial = DateTime.tryParse(_ngayHoc) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null && _selectedCourseCode != null) {
      setState(() {
        _userPickedDate = true;
        _ngayHoc = picked.toIso8601String().slice(0, 10);
      });
      await _loadCourseDetail(
        _selectedCourseCode!,
        syncLatestSessionIfNeeded: false,
      );
    }
  }

  Future<void> _saveAttendance() async {
    final code = _selectedCourseCode;
    if (code == null || code.isEmpty) return;

    setState(() => _savingAttendance = true);
    try {
      final gvCode = (AuthSession.instance.userCode ?? '').trim();
      final records = [];
      for (final raw in _students) {
        final s = _toMap(raw);
        final mssv = (s['MaSinhVien'] ?? s['maSinhVien'] ?? '').toString();
        if (mssv.isEmpty) continue;
        records.add({
          'MaSinhVien': mssv,
          'TrangThai': _attendanceStatus[mssv] ?? 'CoMat',
          'GhiChu': _attendanceNoteCtrls[mssv]?.text.trim() ?? '',
        });
      }

      final res = await http
          .post(
            Uri.parse(
              '${widget.apiBase}/giang-vien/lop-hoc-phan/$code/diem-danh',
            ),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'maGiangVien': gvCode,
              'NgayHoc': _ngayHoc,
              'NoiDungBuoi': _noiDungBuoiCtrl.text.trim(),
              'records': records,
            }),
          )
          .timeout(const Duration(seconds: 10));
      final body = _toMap(jsonDecode(res.body));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            body['message']?.toString() ?? 'Đã lưu điểm danh buổi học.',
          ),
        ),
      );
      _userPickedDate = true;
      await _loadCourseDetail(code, syncLatestSessionIfNeeded: false);
    } finally {
      if (mounted) setState(() => _savingAttendance = false);
    }
  }

  Future<void> _importExcelAttendance() async {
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
          '${widget.apiBase}/giang-vien/lop-hoc-phan/$code/diem-danh/import-excel';

      final request = http.MultipartRequest('POST', Uri.parse(endpoint));
      if (gvCode.isNotEmpty) {
        request.fields['maGiangVien'] = gvCode;
      }
      request.fields['NgayHoc'] = _ngayHoc;
      if (_noiDungBuoiCtrl.text.trim().isNotEmpty) {
        request.fields['NoiDungBuoi'] = _noiDungBuoiCtrl.text.trim();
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
        _userPickedDate = false;
        await _loadCourseDetail(code, syncLatestSessionIfNeeded: true);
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
                          _userPickedDate = false;
                        });
                        await Future.wait([
                          _loadCourseDetail(val),
                          _loadLeaveRequests(val),
                        ]);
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
          final detailBody = _loadingDetail
              ? const Center(child: CircularProgressIndicator())
              : _buildAttendanceAndLeaveBody(isWide: isWide);

          if (isWide) {
            return Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 360,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: Column(
                        children: [
                          _buildCourseHeaderCard(
                            course,
                            courseItems,
                            validSelectedValue,
                          ),
                          const SizedBox(height: 10),
                          _buildLeaveRequestsSection(),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: detailBody),
                ],
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 24),
            children: [
              _buildCourseHeaderCard(course, courseItems, validSelectedValue),
              const SizedBox(height: 10),
              _buildLeaveRequestsSection(),
              const SizedBox(height: 10),
              if (_loadingDetail)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                _buildAttendanceAndLeaveBody(isWide: false),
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

  Widget _buildAttendanceAndLeaveBody({required bool isWide}) {
    final mainList = ListView(
      shrinkWrap: !isWide,
      physics: isWide
          ? const AlwaysScrollableScrollPhysics()
          : const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (!isWide) ...[
          _buildAttendanceControlsCard(),
          const SizedBox(height: 10),
        ],
        if (_students.isEmpty)
          Card(
            color: _cardSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: _cardBorder),
            ),
            child: const Padding(
              padding: EdgeInsets.all(20),
              child: Center(
                child: Text('Chưa có sinh viên cho lớp học phần này.'),
              ),
            ),
          ),
        for (final rawStudent in _students) ...[
          Builder(
            builder: (_) {
              final s = _toMap(rawStudent);
              final mssv = (s['MaSinhVien'] ?? s['maSinhVien'] ?? '')
                  .toString();
              final hoTen = (s['HoTenSinhVien'] ?? s['HoTen'] ?? '').toString();
              final currentStatus = _attendanceStatus[mssv] ?? 'CoMat';
              final attState = (s['TrangThaiChuyenCan'] ?? 'BinhThuong')
                  .toString();
              final isCamThi = attState == 'CamThi';
              final isCanhBao = attState == 'CanhBaoNghiNhieu';

              const statusOptions = [
                ('CoMat', 'Có mặt'),
                ('DiTre', 'Đi trễ'),
                ('VangCoPhep', 'Vắng CP'),
                ('VangKhongPhep', 'Vắng KP'),
              ];

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                color: _cardSurface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: isCamThi
                        ? const Color(0xFFDC2626)
                        : (isCanhBao ? const Color(0xFFD97706) : _cardBorder),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '$hoTen ($mssv)',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: _forestText,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isCamThi
                                  ? const Color(0xFFFDE8E8)
                                  : (isCanhBao
                                        ? const Color(0xFFFEF3C7)
                                        : const Color(0xFFD1FAE5)),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isCamThi
                                  ? 'Cấm thi'
                                  : (isCanhBao
                                        ? 'Cảnh báo nghỉ'
                                        : 'Bình thường'),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: isCamThi
                                    ? const Color(0xFF9B1C1C)
                                    : (isCanhBao
                                          ? const Color(0xFF92400E)
                                          : const Color(0xFF065F46)),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _buildTwoColumnAttendanceTable(s),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final opt in statusOptions)
                            ChoiceChip(
                              label: Text(opt.$2),
                              selected: currentStatus == opt.$1,
                              onSelected: (_) {
                                setState(() {
                                  _attendanceStatus[mssv] = opt.$1;
                                });
                              },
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

    if (!isWide) return mainList;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 320,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 24),
            child: _buildAttendanceControlsCard(),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: mainList),
      ],
    );
  }

  Widget _buildLeaveRequestsSection() {
    if (_loadingLeaveRequests) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          color: _cardSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: _cardBorder),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Đơn nghỉ phép (${_leaveRequests.length}) • ${_selectedCourseCode ?? ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _forestText,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                TextButton.icon(
                  onPressed: () => _loadLeaveRequests(_selectedCourseCode),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Làm mới', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        if (_leaveRequests.isEmpty)
          Card(
            color: _cardSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: _cardBorder),
            ),
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Center(
                child: Text(
                  'Chưa có đơn nghỉ phép nào.',
                  style: TextStyle(fontSize: 12.5),
                ),
              ),
            ),
          ),
        for (final rawDon in _leaveRequests) ...[
          Builder(
            builder: (_) {
              final don = _toMap(rawDon);
              final hoTen = (don['HoTenSinhVien'] ?? '').toString();
              final mssv = (don['MaSinhVien'] ?? '').toString();
              final lopHc = (don['MaLopHanhChinh'] ?? '').toString();
              final tuNgay = (don['TuNgay'] ?? '').toString().slice(0, 10);
              final denNgay = (don['DenNgay'] ?? '').toString().slice(0, 10);
              final trangThai = (don['TrangThaiDuyet'] ?? 'ChoDuyet')
                  .toString();
              final lyDo = (don['LyDo'] ?? '').toString();
              final maLhp = (don['MaLopHocPhan'] ?? '').toString();
              final tenMon = (don['TenMonHoc'] ?? '').toString();
              final minhChungUrl = don['MinhChungUrl']?.toString();
              final fullMinhChungUrl = _buildFileUrl(minhChungUrl);

              final isApproved = trangThai == 'DaDuyet';
              final isRejected = trangThai == 'TuChoi';
              final badgeBg = isApproved
                  ? const Color(0xFFD1FAE5)
                  : (isRejected
                        ? const Color(0xFFFDE8E8)
                        : const Color(0xFFFEF3C7));
              final badgeFg = isApproved
                  ? const Color(0xFF065F46)
                  : (isRejected
                        ? const Color(0xFF9B1C1C)
                        : const Color(0xFF92400E));

              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                color: _cardSurface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: _cardBorder),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              '$hoTen ($mssv)${lopHc.isNotEmpty ? ' • $lopHc' : ''}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: _forestText,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _leaveStatusLabel(trangThai),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: badgeFg,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$tuNgay → $denNgay • ${maLhp.isNotEmpty ? (tenMon.isNotEmpty ? tenMon : maLhp) : 'Nghỉ toàn bộ'}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: _forestText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (lyDo.isNotEmpty && lyDo != 'null') ...[
                        const SizedBox(height: 3),
                        Text(
                          'Lý do: $lyDo',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                      if (fullMinhChungUrl != null) ...[
                        const SizedBox(height: 6),
                        _buildProofWidget(
                          minhChungUrl: minhChungUrl,
                          fullMinhChungUrl: fullMinhChungUrl,
                          title: 'Minh chứng • $hoTen ($mssv)',
                        ),
                      ],
                      if (trangThai == 'ChoDuyet') ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton(
                                onPressed: () =>
                                    _reviewLeaveRequest(don, 'DaDuyet'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: _primaryGreen,
                                  foregroundColor: Colors.white,
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 6,
                                  ),
                                ),
                                child: const Text(
                                  'Duyệt',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () =>
                                    _reviewLeaveRequest(don, 'TuChoi'),
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 6,
                                  ),
                                ),
                                child: const Text(
                                  'Từ chối',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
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

  TableRow _buildSessionTableRow(Map item) {
    final buoiSo = item['BuoiSo'] ?? '';
    final dateStr = (item['NgayHoc'] ?? '').toString().slice(0, 10);
    final isSelectedDay = dateStr == _ngayHoc;
    final st = (item['TrangThai'] ?? 'ChuaDiemDanh').toString();

    return TableRow(
      decoration: BoxDecoration(
        color: isSelectedDay
            ? const Color(0xFFE6F4EE)
            : const Color(0xFFF7FBF9),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: Text(
            'Buổi $buoiSo ($dateStr)',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: isSelectedDay ? FontWeight.w700 : FontWeight.w500,
              color: _forestText,
            ),
          ),
        ),
        Container(
          color: _statusBgColor(st),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
          child: Text(
            _statusLabel(st),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: _statusTextColor(st),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTwoColumnAttendanceTable(Map s) {
    final sessionList = _toMapList(s['ChiTietCacBuoi']);
    final rightSummary = [
      ('Tổng buổi', '${s['TongSoBuoi'] ?? 0}'),
      ('Có mặt', '${s['SoBuoiCoMat'] ?? 0}'),
      ('Đi trễ', '${s['SoBuoiDiTre'] ?? 0}'),
      ('Vắng có phép', '${s['SoBuoiVangCoPhep'] ?? 0}'),
      ('Vắng KP', '${s['SoBuoiVangKhongPhep'] ?? 0}'),
    ];

    final leftRows = <TableRow>[
      if (sessionList.isEmpty)
        const TableRow(
          decoration: BoxDecoration(color: Color(0xFFF7FBF9)),
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Text(
                'Chưa có buổi',
                style: TextStyle(fontSize: 12, color: _forestText),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Text(
                '-',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: _forestText),
              ),
            ),
          ],
        )
      else
        for (final item in sessionList) _buildSessionTableRow(_toMap(item)),
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Table(
            border: TableBorder.all(color: _cardBorder, width: 0.8),
            columnWidths: const {
              0: FlexColumnWidth(1.35),
              1: FixedColumnWidth(76),
            },
            children: leftRows,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Table(
            border: TableBorder.all(color: _cardBorder, width: 0.8),
            columnWidths: const {
              0: FlexColumnWidth(1.4),
              1: FixedColumnWidth(44),
            },
            children: [
              for (final row in rightSummary)
                TableRow(
                  decoration: const BoxDecoration(color: Color(0xFFF7FBF9)),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      child: Text(
                        row.$1,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: _forestText,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 5,
                      ),
                      child: Text(
                        row.$2,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _forestText,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAttendanceControlsCard() {
    var warningOrBannedCount = 0;
    for (final raw in _students) {
      final s = _toMap(raw);
      final st = (s['TrangThaiChuyenCan'] ?? 'BinhThuong').toString();
      if (st != 'BinhThuong') {
        warningOrBannedCount += 1;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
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
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today_rounded, size: 17),
                      label: Text('Ngày: $_ngayHoc'),
                    ),
                    FilledButton.icon(
                      onPressed: _savingAttendance ? null : _saveAttendance,
                      style: FilledButton.styleFrom(
                        backgroundColor: _primaryGreen,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.save_rounded, size: 18),
                      label: Text(
                        _savingAttendance ? 'Đang lưu...' : 'Lưu điểm danh',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _noiDungBuoiCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nội dung buổi học',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _importingExcel ? null : _importExcelAttendance,
                  icon: const Icon(Icons.upload_file_rounded, size: 18),
                  label: Text(
                    _importingExcel ? 'Đang tải...' : 'Import Excel điểm danh',
                  ),
                ),
              ],
            ),
          ),
        ),
        if (!(warningOrBannedCount <= 0)) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF9C3),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFEAB308)),
            ),
            child: Text(
              'Cảnh báo: $warningOrBannedCount sinh viên nghỉ nhiều / cấm thi.',
              style: const TextStyle(
                color: Color(0xFF713F12),
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
        if (_sessions.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < _sessions.length; i++) ...[
                Builder(
                  builder: (_) {
                    final sess = _toMap(_sessions[i]);
                    final dateStr = (sess['NgayHoc'] ?? '').toString().slice(
                      0,
                      10,
                    );
                    final isCurrent = dateStr == _ngayHoc;
                    return ChoiceChip(
                      label: Text('Buổi ${i + 1} ($dateStr)'),
                      selected: isCurrent,
                      onSelected: (_) async {
                        if (dateStr.isNotEmpty && _selectedCourseCode != null) {
                          setState(() {
                            _userPickedDate = true;
                            _ngayHoc = dateStr;
                          });
                          await _loadCourseDetail(
                            _selectedCourseCode!,
                            syncLatestSessionIfNeeded: false,
                          );
                        }
                      },
                    );
                  },
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

extension _SafeStringSlice on String {
  String slice(int start, int end) {
    if (length <= start) return '';
    final safeEnd = end < length ? end : length;
    return substring(start, safeEnd);
  }
}
