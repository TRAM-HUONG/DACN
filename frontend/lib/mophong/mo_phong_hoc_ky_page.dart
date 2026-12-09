import 'dart:convert';

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';
import '../layout/layout.dart';

class _HocKyCourseItem {
  final String maMonHoc;
  final String tenMonHoc;
  final int soTinChi;
  final int tyLeGiuaKy;
  final int tyLeCuoiKy;
  final String? maMonTienQuyet;
  final int hocKyDuKien;
  final String? maHocKy;
  final bool batBuoc;
  final String trangThaiMon;

  final double? baseGk;
  final double? baseCk;
  final double? baseTotal;

  double? diemGiuaKy;
  double? diemCuoiKy;

  _HocKyCourseItem({
    required this.maMonHoc,
    required this.tenMonHoc,
    required this.soTinChi,
    required this.tyLeGiuaKy,
    required this.tyLeCuoiKy,
    this.maMonTienQuyet,
    required this.hocKyDuKien,
    this.maHocKy,
    required this.batBuoc,
    required this.trangThaiMon,
    this.baseGk,
    this.baseCk,
    this.baseTotal,
    this.diemGiuaKy,
    this.diemCuoiKy,
  });

  bool get isCourseScored {
    if (baseTotal != null) return true;
    if (baseGk != null && baseCk != null) return true;
    if (trangThaiMon == 'Dat' || trangThaiMon == 'RotMon') return true;
    return false;
  }

  bool get isGkLocked => baseGk != null || isCourseScored;
  bool get isCkLocked => baseCk != null || isCourseScored;

  double? get diemTongKet {
    if (isCourseScored && baseTotal != null) return baseTotal;
    if (diemGiuaKy == null || diemCuoiKy == null) return null;
    final wGk = tyLeGiuaKy / 100.0;
    final wCk = tyLeCuoiKy / 100.0;
    return double.parse(
      (diemGiuaKy! * wGk + diemCuoiKy! * wCk).toStringAsFixed(2),
    );
  }

  String get diemChu {
    final s = diemTongKet;
    if (s == null) return '-';
    if (s >= 9.0) return 'A+';
    if (s >= 8.5) return 'A';
    if (s >= 8.0) return 'B+';
    if (s >= 7.0) return 'B';
    if (s >= 6.5) return 'C+';
    if (s >= 5.5) return 'C';
    if (s >= 5.0) return 'D+';
    if (s >= 4.0) return 'D';
    return 'F';
  }

  double? get diemHe4 {
    final s = diemTongKet;
    if (s == null) return null;
    if (s >= 8.5) return 4.0;
    if (s >= 8.0) return 3.5;
    if (s >= 7.0) return 3.0;
    if (s >= 6.5) return 2.5;
    if (s >= 5.5) return 2.0;
    if (s >= 5.0) return 1.5;
    if (s >= 4.0) return 1.0;
    return 0.0;
  }

  bool get isPassed {
    final s = diemTongKet;
    return s != null && s >= 4.0;
  }

  Map<String, dynamic> toJson() => {
    'maMonHoc': maMonHoc,
    'tenMonHoc': tenMonHoc,
    'soTinChi': soTinChi,
    'tyLeGiuaKy': tyLeGiuaKy,
    'tyLeCuoiKy': tyLeCuoiKy,
    'maMonTienQuyet': maMonTienQuyet,
    'hocKyDuKien': hocKyDuKien,
    'maHocKy': maHocKy,
    'batBuoc': batBuoc,
    'trangThaiMon': trangThaiMon,
    'baseGk': baseGk,
    'baseCk': baseCk,
    'baseTotal': baseTotal,
    'diemGiuaKy': diemGiuaKy,
    'diemCuoiKy': diemCuoiKy,
    'diemTongKet': diemTongKet,
    'diemChu': diemChu,
    'diemHe4': diemHe4,
  };
}

class MoPhongHocKyPage extends StatefulWidget {
  const MoPhongHocKyPage({super.key});

  @override
  State<MoPhongHocKyPage> createState() => _MoPhongHocKyPageState();
}

class _MoPhongHocKyPageState extends State<MoPhongHocKyPage> {
  static String get _apiBase {
    if (kIsWeb) return 'https://dacn-onwe.onrender.com/api';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'https://dacn-onwe.onrender.com/api';
      default:
        return 'https://dacn-onwe.onrender.com/api';
    }
  }

  static const Color _bgDarkEmerald = Color(0xFF14362B);
  static const Color _cardEmerald = Color(0xFF1D493B);
  static const Color _cardElevated = Color(0xFF255B4A);
  static const Color _cardLocked = Color(0xFF173B30);
  static const Color _borderEmerald = Color(0xFF397A64);
  static const Color _accentMint = Color(0xFF6EE7B7);
  static const Color _accentGold = Color(0xFFFCD34D);
  static const Color _accentDanger = Color(0xFFFCA5A5);
  static const Color _textLight = Color(0xFFECFDF5);
  static const Color _textMuted = Color(0xFFA7F3D0);

  bool _loading = true;
  bool _savingHistory = false;
  bool _showHistoryPanel = false;
  bool _appliedRouteArgs = false;
  String? _error;
  String? _loadedMssv;

  double _currentCpa = 0;
  double _currentGpa = 0;
  int _currentCreditsEarned = 0;
  int _currentCreditsDebt = 0;
  String _currentRank = 'Chưa xếp loại';
  String? _latestSemesterCode;

  int? _selectedSemester;
  List<int> _plannedSemesters = [];
  List<_HocKyCourseItem> _allCurriculumCourses = [];
  List<_HocKyCourseItem> _simCourses = [];
  List _historyItems = [];

  final TextEditingController _targetCpaController = TextEditingController(
    text: '2.50',
  );
  double _targetCpa = 2.50;

  Map<String, dynamic> _asMap(dynamic item) {
    final map = <String, dynamic>{};
    if (item is Map) {
      item.forEach((k, v) => map[k.toString()] = v);
    }
    return map;
  }

  Map<String, dynamic> _decodeJsonObject(String rawBody, int statusCode) {
    final decoded = jsonDecode(rawBody);
    if (decoded is Map) return _asMap(decoded);
    throw Exception('Dữ liệu không hợp lệ (HTTP $statusCode)');
  }

  dynamic _extractHistoryId(Map<String, dynamic> record) {
    return record['MaLichSuMoPhong'] ??
        record['maLichSuMoPhong'] ??
        record['Id'] ??
        record['id'];
  }

  @override
  void initState() {
    super.initState();
    AuthSession.instance.addListener(_onSessionChanged);
    _targetCpaController.addListener(() {
      final parsed = double.tryParse(
        _targetCpaController.text.replaceAll(',', '.').trim(),
      );
      if (parsed != null && parsed >= 0 && parsed <= 4.0) {
        setState(() => _targetCpa = parsed);
      }
    });
    _loadData();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_appliedRouteArgs && !_loading && _error == null) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map) {
        _appliedRouteArgs = true;
        _restoreFromHistory(_asMap(args));
      }
    }
  }

  @override
  void dispose() {
    AuthSession.instance.removeListener(_onSessionChanged);
    _targetCpaController.dispose();
    super.dispose();
  }

  void _onSessionChanged() {
    final mssv = (AuthSession.instance.userCode ?? '').trim();
    if (mssv.isEmpty) {
      if (!mounted) return;
      setState(() {
        _loadedMssv = null;
        _selectedSemester = null;
        _simCourses = [];
        _historyItems = [];
        _loading = false;
        _error =
            'Vui lòng đăng nhập bằng tài khoản sinh viên để mô phỏng điểm.';
      });
      return;
    }
    if (mssv != _loadedMssv) {
      _loadData();
    }
  }

  Future<void> _loadData() async {
    final mssv = (AuthSession.instance.userCode ?? '').trim();
    if (mssv.isEmpty) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            'Vui lòng đăng nhập bằng tài khoản sinh viên để mô phỏng điểm.';
      });
      return;
    }

    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final res = await http
          .get(Uri.parse('$_apiBase/mo-phong/sinh-vien/$mssv'))
          .timeout(const Duration(seconds: 10));

      final body = _decodeJsonObject(res.body, res.statusCode);
      if (res.statusCode == 200 && body['success'] == true) {
        final baseline = _asMap(body['baseline']);
        final semestersSummary =
            (body['semestersSummary'] as List<dynamic>?) ?? [];
        final latestSem = semestersSummary.isNotEmpty
            ? _asMap(semestersSummary.first)
            : <String, dynamic>{};

        final rawSemesters = (body['plannedSemesters'] as List<dynamic>?) ?? [];
        final rawCourses = (body['curriculumCourses'] as List<dynamic>?) ?? [];
        final rawHistory = (body['history'] as List<dynamic>?) ?? [];

        final semesters = <int>[];
        for (final s in rawSemesters) {
          final n = int.tryParse(s.toString());
          if (n != null && !semesters.contains(n)) {
            semesters.add(n);
          }
        }

        final curriculum = <_HocKyCourseItem>[];
        for (final raw in rawCourses) {
          if (raw is Map) {
            final m = _asMap(raw);
            final gk = double.tryParse(m['diemGiuaKy']?.toString() ?? '');
            final ck = double.tryParse(m['diemCuoiKy']?.toString() ?? '');
            final total = double.tryParse(m['diemTongKet']?.toString() ?? '');
            curriculum.add(
              _HocKyCourseItem(
                maMonHoc: (m['maMonHoc'] ?? '').toString(),
                tenMonHoc: (m['tenMonHoc'] ?? '').toString(),
                soTinChi: int.tryParse(m['soTinChi']?.toString() ?? '0') ?? 0,
                tyLeGiuaKy:
                    int.tryParse(m['tyLeGiuaKy']?.toString() ?? '30') ?? 30,
                tyLeCuoiKy:
                    int.tryParse(m['tyLeCuoiKy']?.toString() ?? '70') ?? 70,
                maMonTienQuyet: m['maMonTienQuyet']?.toString(),
                hocKyDuKien:
                    int.tryParse(m['hocKyDuKien']?.toString() ?? '1') ?? 1,
                maHocKy: m['maHocKyDaHoc']?.toString(),
                batBuoc: m['batBuoc'] == true,
                trangThaiMon: (m['trangThaiMon'] ?? 'ChuaHoc').toString(),
                baseGk: gk,
                baseCk: ck,
                baseTotal: total,
                diemGiuaKy: gk,
                diemCuoiKy: ck,
              ),
            );
          }
        }

        final historyList = [];
        for (final h in rawHistory) {
          if (h is Map) historyList.add(_asMap(h));
        }

        if (!mounted) return;
        setState(() {
          _loadedMssv = mssv;
          _currentCpa =
              double.tryParse(baseline['currentCpa']?.toString() ?? '0') ?? 0;
          _currentGpa =
              double.tryParse(latestSem['DiemGPA']?.toString() ?? '0') ?? 0;
          _currentCreditsEarned =
              int.tryParse(
                baseline['currentCreditsEarned']?.toString() ?? '0',
              ) ??
              0;
          _currentCreditsDebt =
              int.tryParse(baseline['currentCreditsDebt']?.toString() ?? '0') ??
              0;
          _currentRank = (baseline['xepLoaiHocLuc'] ?? 'Chưa xếp loại')
              .toString();
          _latestSemesterCode = baseline['latestSemesterCode']?.toString();
          _plannedSemesters = semesters.isNotEmpty ? semesters : [1];
          _allCurriculumCourses = curriculum;
          _historyItems = historyList;
          _selectedSemester = null;
          _simCourses = [];
          _loading = false;
        });

        if (!_appliedRouteArgs && mounted) {
          final args = ModalRoute.of(context)?.settings.arguments;
          if (args is Map) {
            _appliedRouteArgs = true;
            _restoreFromHistory(_asMap(args));
          }
        }
      } else {
        throw Exception(
          body['message']?.toString() ?? 'HTTP ${res.statusCode}',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Không thể tải dữ liệu mô phỏng: $e';
      });
    }
  }

  Future<void> _refreshHistoryOnly() async {
    final mssv = (AuthSession.instance.userCode ?? '').trim();
    if (mssv.isEmpty) return;
    try {
      final res = await http
          .get(Uri.parse('$_apiBase/mo-phong/lich-su/$mssv'))
          .timeout(const Duration(seconds: 10));
      final body = _decodeJsonObject(res.body, res.statusCode);
      if (res.statusCode == 200 && body['success'] == true) {
        final rawHistory = (body['history'] as List<dynamic>?) ?? [];
        final list = [];
        for (final h in rawHistory) {
          if (h is Map) list.add(_asMap(h));
        }
        if (!mounted) return;
        setState(() => _historyItems = list);
      }
    } catch (_) {}
  }

  Future<void> _deleteHistoryRecord(Map<String, dynamic> record) async {
    final id = _extractHistoryId(record);
    if (id == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không tìm thấy mã kịch bản để xóa.')),
      );
      return;
    }

    final tenKichBan =
        (record['TenKichBan'] ??
                'Kịch bản HK dự kiến ${record['HocKyDuKien'] ?? ''}')
            .toString();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardEmerald,
        title: const Text(
          'Xóa lịch sử mô phỏng',
          style: TextStyle(color: _textLight, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Bạn có chắc muốn xóa "$tenKichBan" không?',
          style: const TextStyle(color: _textLight),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy', style: TextStyle(color: _textMuted)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: _accentDanger,
              foregroundColor: _bgDarkEmerald,
            ),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final res = await http
          .delete(Uri.parse('$_apiBase/mo-phong/lich-su/$id'))
          .timeout(const Duration(seconds: 10));

      final body = _decodeJsonObject(res.body, res.statusCode);
      if (!mounted) return;

      if (res.statusCode == 200 && body['success'] == true) {
        setState(() {
          _historyItems.removeWhere(
            (item) =>
                _extractHistoryId(_asMap(item)).toString() == id.toString(),
          );
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã xóa kịch bản mô phỏng.')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              body['message']?.toString() ?? 'Không thể xóa kịch bản.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Lỗi khi xóa kịch bản: $e')));
    }
  }

  Future<void> _saveSimulation({
    required double projectedCpa,
    required double simGpa,
    required int projectedEarned,
    required int projectedDebt,
  }) async {
    final mssv = (AuthSession.instance.userCode ?? '').trim();
    if (mssv.isEmpty || _selectedSemester == null || _savingHistory) return;

    final defaultName = 'Kịch bản môn HK dự kiến $_selectedSemester';
    final nameController = TextEditingController(text: defaultName);
    final tenKichBan = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardEmerald,
        title: const Text(
          'Lưu lịch sử mô phỏng',
          style: TextStyle(color: _textLight, fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: nameController,
          style: const TextStyle(color: _textLight),
          decoration: InputDecoration(
            labelText: 'Tên kịch bản (tùy chọn)',
            labelStyle: const TextStyle(color: _textMuted),
            filled: true,
            fillColor: _cardElevated,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text('Hủy', style: TextStyle(color: _textMuted)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, nameController.text.trim()),
            style: FilledButton.styleFrom(
              backgroundColor: _accentMint,
              foregroundColor: _bgDarkEmerald,
            ),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    nameController.dispose();

    if (tenKichBan == null) return;

    setState(() => _savingHistory = true);
    try {
      final res = await http
          .post(
            Uri.parse('$_apiBase/mo-phong/lich-su'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'maSinhVien': mssv,
              'hocKyDuKien': _selectedSemester,
              'tenKichBan': tenKichBan.isEmpty ? defaultName : tenKichBan,
              'cpaHienTai': double.parse(_currentCpa.toStringAsFixed(2)),
              'cpaDuKien': double.parse(projectedCpa.toStringAsFixed(2)),
              'gpaMoPhong': double.parse(simGpa.toStringAsFixed(2)),
              'cpaMucTieu': double.parse(_targetCpa.toStringAsFixed(2)),
              'tinChiTichLuyDuKien': projectedEarned,
              'tinChiNoDuKien': projectedDebt,
              'chiTietMon': _simCourses.map((e) => e.toJson()).toList(),
            }),
          )
          .timeout(const Duration(seconds: 10));

      final body = _decodeJsonObject(res.body, res.statusCode);
      if (!mounted) return;
      if ((res.statusCode == 200 || res.statusCode == 201) &&
          body['success'] == true) {
        final rawHistory = (body['history'] as List<dynamic>?) ?? [];
        final list = [];
        for (final h in rawHistory) {
          if (h is Map) list.add(_asMap(h));
        }
        setState(() {
          _historyItems = list;
          _showHistoryPanel = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã lưu lịch sử mô phỏng.')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              body['message']?.toString() ?? 'Không thể lưu lịch sử mô phỏng.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi khi lưu lịch sử mô phỏng: $e')),
      );
    } finally {
      if (mounted) setState(() => _savingHistory = false);
    }
  }

  void _restoreFromHistory(Map<String, dynamic> record) {
    final sem = int.tryParse(record['HocKyDuKien']?.toString() ?? '1') ?? 1;
    final rawJson = record['ChiTietMonJson'];
    List<dynamic> parsedList = [];
    if (rawJson is String && rawJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawJson);
        if (decoded is List<dynamic>) parsedList = decoded;
      } catch (_) {}
    } else if (rawJson is List<dynamic>) {
      parsedList = rawJson;
    }

    final isSemesterGpaRecord =
        parsedList.isNotEmpty &&
        parsedList.first is Map &&
        _asMap(parsedList.first).containsKey('semesterOrder');

    if (isSemesterGpaRecord) {
      Navigator.pushReplacementNamed(
        context,
        '/mo-phong/tich-luy',
        arguments: record,
      );
      return;
    }

    final restored = <_HocKyCourseItem>[];
    for (final item in parsedList) {
      if (item is Map) {
        final m = _asMap(item);
        restored.add(
          _HocKyCourseItem(
            maMonHoc: (m['maMonHoc'] ?? '').toString(),
            tenMonHoc: (m['tenMonHoc'] ?? '').toString(),
            soTinChi: int.tryParse(m['soTinChi']?.toString() ?? '0') ?? 0,
            tyLeGiuaKy: int.tryParse(m['tyLeGiuaKy']?.toString() ?? '30') ?? 30,
            tyLeCuoiKy: int.tryParse(m['tyLeCuoiKy']?.toString() ?? '70') ?? 70,
            maMonTienQuyet: m['maMonTienQuyet']?.toString(),
            hocKyDuKien:
                int.tryParse(m['hocKyDuKien']?.toString() ?? '$sem') ?? sem,
            maHocKy: m['maHocKy']?.toString(),
            batBuoc: m['batBuoc'] == true,
            trangThaiMon: (m['trangThaiMon'] ?? 'ChuaHoc').toString(),
            baseGk: double.tryParse(m['baseGk']?.toString() ?? ''),
            baseCk: double.tryParse(m['baseCk']?.toString() ?? ''),
            baseTotal: double.tryParse(m['baseTotal']?.toString() ?? ''),
            diemGiuaKy: double.tryParse(m['diemGiuaKy']?.toString() ?? ''),
            diemCuoiKy: double.tryParse(m['diemCuoiKy']?.toString() ?? ''),
          ),
        );
      }
    }

    final target = double.tryParse(record['CpaMucTieu']?.toString() ?? '');
    setState(() {
      _selectedSemester = sem;
      _simCourses = restored;
      if (target != null && target >= 0 && target <= 4.0) {
        _targetCpa = target;
        _targetCpaController.text = target.toStringAsFixed(2);
      }
    });
  }

  List<_HocKyCourseItem> _cloneCoursesForSemester(int semester) {
    return _allCurriculumCourses
        .where((c) => c.hocKyDuKien == semester)
        .map(
          (c) => _HocKyCourseItem(
            maMonHoc: c.maMonHoc,
            tenMonHoc: c.tenMonHoc,
            soTinChi: c.soTinChi,
            tyLeGiuaKy: c.tyLeGiuaKy,
            tyLeCuoiKy: c.tyLeCuoiKy,
            maMonTienQuyet: c.maMonTienQuyet,
            hocKyDuKien: c.hocKyDuKien,
            maHocKy: c.maHocKy,
            batBuoc: c.batBuoc,
            trangThaiMon: c.trangThaiMon,
            baseGk: c.baseGk,
            baseCk: c.baseCk,
            baseTotal: c.baseTotal,
            diemGiuaKy: c.baseGk,
            diemCuoiKy: c.baseCk,
          ),
        )
        .toList();
  }

  double? _parseScoreInput(String raw) {
    final cleaned = raw.replaceAll(',', '.').trim();
    if (cleaned.isEmpty) return null;
    final val = double.tryParse(cleaned);
    if (val == null) return null;
    return val.clamp(0.0, 10.0).toDouble();
  }

  void _handleNav(BuildContext context, int index) {
    final isStudent = AuthSession.instance.isStudent;
    final routes = isStudent
        ? [
            '/',
            '/tra-cuu-nganh',
            '/mo-phong',
            '/thoi-khoa-bieu',
            '/canh-bao-hoc-phan',
          ]
        : ['/', '/tra-cuu-nganh', '/van-ban-chi-dao'];
    if (index < 0 || index >= routes.length) return;
    final target = routes[index];
    if (ModalRoute.of(context)?.settings.name != target) {
      if (target == '/') {
        Navigator.of(context).popUntil((route) => route.isFirst);
      } else {
        Navigator.pushNamed(context, target);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isCourseSimActive = _selectedSemester != null;

    int simCreditsTotal = 0;
    int simCreditsPassed = 0;
    int simCreditsFailed = 0;
    double simWeightedPoints4 = 0;

    if (isCourseSimActive) {
      for (final c in _simCourses) {
        final int tc = c.soTinChi;
        simCreditsTotal = simCreditsTotal + tc;
        final g4 = c.diemHe4;
        final total10 = c.diemTongKet;
        if (total10 != null && g4 != null) {
          simWeightedPoints4 += g4 * tc;
          if (total10 >= 4.0) {
            simCreditsPassed = simCreditsPassed + tc;
          } else {
            simCreditsFailed = simCreditsFailed + tc;
          }
        }
      }
    }

    final simGpa = simCreditsTotal > 0
        ? simWeightedPoints4 / simCreditsTotal
        : 0.0;

    final baseTotalCredits = _currentCreditsEarned + _currentCreditsDebt;
    final combinedCredits = baseTotalCredits + simCreditsTotal;
    final projectedCpa = isCourseSimActive && combinedCredits > 0
        ? ((_currentCpa * baseTotalCredits) + simWeightedPoints4) /
              combinedCredits
        : _currentCpa;

    final projectedEarned = isCourseSimActive
        ? _currentCreditsEarned + simCreditsPassed
        : _currentCreditsEarned;
    final projectedDebt = isCourseSimActive
        ? _currentCreditsDebt + simCreditsFailed
        : _currentCreditsDebt;
    final deltaCpa = projectedCpa - _currentCpa;

    double? requiredSimGpa;
    String goalSeekNote = '';
    if (isCourseSimActive) {
      if (simCreditsTotal <= 0) {
        goalSeekNote = 'Danh sách môn của học kỳ hiện chưa có môn nào.';
      } else {
        final neededTotalPoints =
            (_targetCpa * combinedCredits) - (_currentCpa * baseTotalCredits);
        final neededGpa = neededTotalPoints / simCreditsTotal;
        requiredSimGpa = neededGpa;
        if (neededGpa <= 0) {
          goalSeekNote = 'CPA hiện tại đã đạt hoặc vượt mục tiêu $_targetCpa.';
        } else if (neededGpa > 4.0) {
          goalSeekNote =
              'Mục tiêu CPA $_targetCpa vượt mức tối đa 4.00 cho $simCreditsTotal tín chỉ của học kỳ này.';
        } else {
          goalSeekNote =
              'Cần đạt tối thiểu ${neededGpa.toStringAsFixed(2)} / 4.00 ở $simCreditsTotal tín chỉ của học kỳ.';
        }
      }
    }

    return AppLayout(
      title: 'Mô phỏng theo điểm học kỳ',
      currentIndex: 2,
      onNavTap: (index) => _handleNav(context, index),
      body: Container(
        color: _bgDarkEmerald,
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: _accentMint))
            : _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: _textLight),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _loadData,
                        style: FilledButton.styleFrom(
                          backgroundColor: _accentMint,
                          foregroundColor: _bgDarkEmerald,
                        ),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Thử lại'),
                      ),
                    ],
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 16,
                ),
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _cardEmerald,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _borderEmerald),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          runAlignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            const Text(
                              'TÍCH LŨY HIỆN TẠI',
                              style: TextStyle(
                                color: _accentMint,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              _latestSemesterCode != null
                                  ? 'Cập nhật đến HK $_latestSemesterCode • $_currentRank'
                                  : _currentRank,
                              style: const TextStyle(
                                color: _textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            _StatPill(
                              label: 'CPA hiện tại',
                              value: _currentCpa.toStringAsFixed(2),
                              color: _accentMint,
                            ),
                            _StatPill(
                              label: 'GPA kỳ gần nhất',
                              value: _currentGpa.toStringAsFixed(2),
                              color: _accentGold,
                            ),
                            _StatPill(
                              label: 'Tín chỉ tích lũy',
                              value: '$_currentCreditsEarned TC',
                              color: _textLight,
                            ),
                            _StatPill(
                              label: 'Tín chỉ nợ',
                              value: '$_currentCreditsDebt TC',
                              color: _currentCreditsDebt > 0
                                  ? _accentDanger
                                  : _textLight,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _cardEmerald,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _borderEmerald),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      runAlignment: WrapAlignment.center,
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            const Text(
                              'Chọn học kỳ:',
                              style: TextStyle(
                                color: _textLight,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                color: _cardElevated,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: _accentMint),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<int?>(
                                  value: _selectedSemester,
                                  hint: const Text(
                                    '-- Chọn học kỳ --',
                                    style: TextStyle(color: _textMuted),
                                  ),
                                  dropdownColor: _cardElevated,
                                  style: const TextStyle(
                                    color: _textLight,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  iconEnabledColor: _accentMint,
                                  items: [
                                    for (final sem in _plannedSemesters)
                                      DropdownMenuItem<int?>(
                                        value: sem,
                                        child: Text('Học kỳ dự kiến $sem'),
                                      ),
                                  ],
                                  onChanged: (sem) => setState(() {
                                    _selectedSemester = sem;
                                    _simCourses = sem == null
                                        ? []
                                        : _cloneCoursesForSemester(sem);
                                  }),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (_selectedSemester != null)
                              OutlinedButton.icon(
                                onPressed: () => setState(
                                  () => _simCourses = _cloneCoursesForSemester(
                                    _selectedSemester!,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: _accentMint,
                                  side: const BorderSide(color: _accentMint),
                                ),
                                icon: const Icon(
                                  Icons.restore_rounded,
                                  size: 18,
                                ),
                                label: const Text('Khôi phục đủ môn'),
                              ),
                            if (_selectedSemester != null)
                              FilledButton.icon(
                                onPressed: _savingHistory
                                    ? null
                                    : () => _saveSimulation(
                                        projectedCpa: projectedCpa,
                                        simGpa: simGpa,
                                        projectedEarned: projectedEarned,
                                        projectedDebt: projectedDebt,
                                      ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: _accentMint,
                                  foregroundColor: _bgDarkEmerald,
                                ),
                                icon: _savingHistory
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.save_rounded, size: 18),
                                label: const Text('Lưu mô phỏng'),
                              ),
                            OutlinedButton.icon(
                              onPressed: () async {
                                final next = !_showHistoryPanel;
                                setState(() => _showHistoryPanel = next);
                                if (next) await _refreshHistoryOnly();
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _accentGold,
                                side: const BorderSide(color: _accentGold),
                              ),
                              icon: const Icon(Icons.history_rounded, size: 18),
                              label: Text('Lịch sử (${_historyItems.length})'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (_showHistoryPanel) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _cardEmerald,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: _accentGold),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Text(
                                  'LỊCH SỬ MÔ PHỎNG ĐÃ LƯU',
                                  style: TextStyle(
                                    color: _accentGold,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () =>
                                    setState(() => _showHistoryPanel = false),
                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: _textMuted,
                                ),
                              ),
                            ],
                          ),
                          if (_historyItems.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Text(
                                'Chưa có kịch bản mô phỏng nào được lưu.',
                                style: TextStyle(color: _textMuted),
                              ),
                            )
                          else
                            for (final rec in _historyItems) ...[
                              Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: _cardElevated,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: _borderEmerald),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      (rec['TenKichBan'] ??
                                              'Kịch bản HK dự kiến ${rec['HocKyDuKien'] ?? ''}')
                                          .toString(),
                                      style: const TextStyle(
                                        color: _textLight,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'GPA: ${rec['GpaMoPhong'] ?? '-'} • CPA dự kiến: ${rec['CpaDuKien'] ?? '-'} (gốc ${rec['CpaHienTai'] ?? '-'})',
                                      style: const TextStyle(
                                        color: _accentMint,
                                        fontSize: 12,
                                      ),
                                    ),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        TextButton.icon(
                                          onPressed: () =>
                                              _deleteHistoryRecord(_asMap(rec)),
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                            color: _accentDanger,
                                          ),
                                          label: const Text(
                                            'Xóa',
                                            style: TextStyle(
                                              color: _accentDanger,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        TextButton(
                                          onPressed: () =>
                                              _restoreFromHistory(_asMap(rec)),
                                          child: const Text(
                                            'Nạp lại kịch bản',
                                            style: TextStyle(
                                              color: _accentGold,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                        ],
                      ),
                    ),
                  ],
                  if (isCourseSimActive) ...[
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, box) {
                        final cols = box.maxWidth >= 700 ? 4 : 2;
                        final deltaStr =
                            '${deltaCpa >= 0 ? '+' : ''}${deltaCpa.toStringAsFixed(2)} so với gốc (${_currentCpa.toStringAsFixed(2)})';
                        return GridView.count(
                          crossAxisCount: cols,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: cols == 4 ? 1.65 : 1.5,
                          children: [
                            _MetricTile(
                              title: 'CPA dự kiến tổng',
                              value: projectedCpa.toStringAsFixed(2),
                              sub: deltaStr,
                              color: deltaCpa >= 0
                                  ? _accentMint
                                  : _accentDanger,
                            ),
                            _MetricTile(
                              title: 'GPA mô phỏng',
                              value: simGpa.toStringAsFixed(2),
                              sub: '$simCreditsTotal TC',
                              color: _accentGold,
                            ),
                            _MetricTile(
                              title: 'Tín chỉ tích lũy dự kiến',
                              value: '$projectedEarned TC',
                              sub: 'Gốc: $_currentCreditsEarned TC',
                              color: _accentMint,
                            ),
                            _MetricTile(
                              title: 'Tín chỉ nợ dự kiến',
                              value: '$projectedDebt TC',
                              sub: 'Gốc: $_currentCreditsDebt TC',
                              color: projectedDebt > 0
                                  ? _accentDanger
                                  : _textLight,
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _cardEmerald,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color:
                              (requiredSimGpa != null && requiredSimGpa > 4.0)
                              ? _accentDanger
                              : _borderEmerald,
                        ),
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        runAlignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 10,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.track_changes_rounded,
                                color: _accentGold,
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                'Mục tiêu CPA:',
                                style: TextStyle(
                                  color: _textLight,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 82,
                                child: TextField(
                                  controller: _targetCpaController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  style: const TextStyle(
                                    color: _textLight,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    filled: true,
                                    fillColor: _cardElevated,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: const BorderSide(
                                        color: _accentMint,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 460),
                            child: Text(
                              goalSeekNote,
                              style: TextStyle(
                                color:
                                    (requiredSimGpa != null &&
                                        requiredSimGpa > 4.0)
                                    ? _accentDanger
                                    : _accentMint,
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (int i = 0; i < _simCourses.length; i++)
                      _buildCourseCard(i, _simCourses[i]),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _buildCourseCard(int index, _HocKyCourseItem item) {
    final total10 = item.diemTongKet;
    final passed = item.isPassed;
    final lockedCourse = item.isCourseScored;

    return Container(
      key: ValueKey('${_selectedSemester}_${item.maMonHoc}_$index'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: lockedCourse ? _cardLocked : _cardEmerald,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: lockedCourse
              ? _borderEmerald.withOpacity(0.65)
              : _borderEmerald,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item.tenMonHoc} (${item.maMonHoc})',
                      style: const TextStyle(
                        color: _textLight,
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.soTinChi} TC • Tỷ lệ GK ${item.tyLeGiuaKy}% / CK ${item.tyLeCuoiKy}%${item.maMonTienQuyet != null ? ' • Tiên quyết: ${item.maMonTienQuyet}' : ''}',
                      style: const TextStyle(color: _textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Xóa môn khỏi học kỳ mô phỏng',
                onPressed: () => setState(() => _simCourses.removeAt(index)),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: _accentDanger,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  initialValue: item.diemGiuaKy?.toString() ?? '',
                  enabled: !item.isGkLocked,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: TextStyle(
                    color: item.isGkLocked ? _textMuted : _textLight,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Điểm GK (${item.tyLeGiuaKy}%)',
                    labelStyle: const TextStyle(
                      color: _textMuted,
                      fontSize: 12,
                    ),
                    isDense: true,
                    filled: true,
                    fillColor: item.isGkLocked ? _bgDarkEmerald : _cardElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: _borderEmerald),
                    ),
                  ),
                  onChanged: item.isGkLocked
                      ? null
                      : (v) => setState(
                          () => item.diemGiuaKy = _parseScoreInput(v),
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  initialValue: item.diemCuoiKy?.toString() ?? '',
                  enabled: !item.isCkLocked,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: TextStyle(
                    color: item.isCkLocked ? _textMuted : _textLight,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Điểm CK (${item.tyLeCuoiKy}%)',
                    labelStyle: const TextStyle(
                      color: _textMuted,
                      fontSize: 12,
                    ),
                    isDense: true,
                    filled: true,
                    fillColor: item.isCkLocked ? _bgDarkEmerald : _cardElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: _borderEmerald),
                    ),
                  ),
                  onChanged: item.isCkLocked
                      ? null
                      : (v) => setState(
                          () => item.diemCuoiKy = _parseScoreInput(v),
                        ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runAlignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                total10 == null
                    ? 'Tổng kết: - • Điểm chữ: -'
                    : 'Tổng kết: ${total10.toStringAsFixed(2)} • Chữ: ${item.diemChu} • Hệ 4: ${item.diemHe4?.toStringAsFixed(2)}',
                style: const TextStyle(
                  color: _textLight,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
              if (total10 != null)
                Text(
                  passed ? 'Đạt' : 'Rớt môn (< 4.0)',
                  style: TextStyle(
                    color: passed ? _accentMint : _accentDanger,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatPill({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF255B4A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF397A64)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(color: Color(0xFFA7F3D0), fontSize: 11),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String title;
  final String value;
  final String sub;
  final Color color;

  const _MetricTile({
    required this.title,
    required this.value,
    required this.sub,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1D493B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF397A64)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFFA7F3D0),
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            style: const TextStyle(color: Color(0xFFECFDF5), fontSize: 11),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
