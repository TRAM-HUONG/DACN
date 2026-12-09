import 'dart:convert';

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';
import '../layout/layout.dart';

class _TichLuySemesterItem {
  final int semesterOrder;
  final String? maHocKy;
  final String tenHienThi;
  final bool isLocked;
  final int baseCredits;
  final double? baseGpa;
  final double? baseCpa;

  double? simGpa;
  int simCredits;

  _TichLuySemesterItem({
    required this.semesterOrder,
    this.maHocKy,
    required this.tenHienThi,
    required this.isLocked,
    required this.baseCredits,
    this.baseGpa,
    this.baseCpa,
    this.simGpa,
    required this.simCredits,
  });

  Map<String, dynamic> toJson() => {
    'semesterOrder': semesterOrder,
    'maHocKy': maHocKy,
    'tenHienThi': tenHienThi,
    'isLocked': isLocked,
    'baseCredits': baseCredits,
    'baseGpa': baseGpa,
    'baseCpa': baseCpa,
    'simGpa': simGpa,
    'simCredits': simCredits,
  };
}

class MoPhongTichLuyPage extends StatefulWidget {
  const MoPhongTichLuyPage({super.key});

  @override
  State<MoPhongTichLuyPage> createState() => _MoPhongTichLuyPageState();
}

class _MoPhongTichLuyPageState extends State<MoPhongTichLuyPage> {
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

  List<int> _plannedSemesters = [];
  List<dynamic> _rawSemestersSummary = [];
  List<_TichLuySemesterItem> _simSemesters = [];
  List _historyItems = [];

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
    super.dispose();
  }

  void _onSessionChanged() {
    final mssv = (AuthSession.instance.userCode ?? '').trim();
    if (mssv.isEmpty) {
      if (!mounted) return;
      setState(() {
        _loadedMssv = null;
        _simSemesters = [];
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

  List<_TichLuySemesterItem> _buildSemesterGpaList(
    List<dynamic> semestersSummary,
    List<int> planned,
    List<dynamic> rawCourses,
  ) {
    final items = <_TichLuySemesterItem>[];
    final seenOrders = <int>{};

    int idx = 1;
    for (final raw in semestersSummary) {
      if (raw is Map) {
        final m = _asMap(raw);
        final maHk = (m['MaHocKy'] ?? '').toString();
        final trangThaiHk = (m['TrangThaiHocKy'] ?? '').toString();
        final tcDangKy =
            int.tryParse(m['SoTinChiDangKy']?.toString() ?? '0') ?? 0;
        final tcDat = int.tryParse(m['SoTinChiDat']?.toString() ?? '0') ?? 0;
        final credits = tcDangKy > 0 ? tcDangKy : tcDat;
        final gpa = double.tryParse(m['DiemGPA']?.toString() ?? '');
        final cpa = double.tryParse(m['DiemCPA']?.toString() ?? '');
        final locked = trangThaiHk == 'DaKetThuc' || gpa != null;

        items.add(
          _TichLuySemesterItem(
            semesterOrder: idx,
            maHocKy: maHk.isEmpty ? null : maHk,
            tenHienThi: maHk.isNotEmpty ? 'Học kỳ $maHk' : 'Học kỳ $idx',
            isLocked: locked,
            baseCredits: credits,
            baseGpa: gpa,
            baseCpa: cpa,
            simGpa: gpa,
            simCredits: credits > 0 ? credits : 12,
          ),
        );
        seenOrders.add(idx);
        idx++;
      }
    }

    final maxSem = planned.isNotEmpty
        ? planned.reduce((a, b) => a > b ? a : b)
        : idx;

    for (int s = 1; s <= maxSem; s++) {
      if (seenOrders.contains(s)) continue;
      int totalTc = 0;
      for (final rc in rawCourses) {
        if (rc is Map) {
          final cm = _asMap(rc);
          final hk = int.tryParse(cm['hocKyDuKien']?.toString() ?? '1') ?? 1;
          if (hk == s) {
            totalTc += int.tryParse(cm['soTinChi']?.toString() ?? '0') ?? 0;
          }
        }
      }
      items.add(
        _TichLuySemesterItem(
          semesterOrder: s,
          maHocKy: null,
          tenHienThi: 'Học kỳ dự kiến $s',
          isLocked: false,
          baseCredits: totalTc,
          baseGpa: null,
          baseCpa: null,
          simGpa: null,
          simCredits: totalTc > 0 ? totalTc : 12,
        ),
      );
      seenOrders.add(s);
    }

    return items;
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

        final historyList = [];
        for (final h in rawHistory) {
          if (h is Map) historyList.add(_asMap(h));
        }

        final semList = _buildSemesterGpaList(
          semestersSummary,
          semesters.isNotEmpty ? semesters : [1],
          rawCourses,
        );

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
          _rawSemestersSummary = semestersSummary;
          _simSemesters = semList;
          _historyItems = historyList;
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
  }) async {
    final mssv = (AuthSession.instance.userCode ?? '').trim();
    if (mssv.isEmpty || _savingHistory) return;

    const defaultName = 'Kịch bản tích lũy theo từng học kỳ';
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

    final int hocKyLuu = _plannedSemesters.isNotEmpty
        ? _plannedSemesters.last
        : 1;

    setState(() => _savingHistory = true);
    try {
      final res = await http
          .post(
            Uri.parse('$_apiBase/mo-phong/lich-su'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'maSinhVien': mssv,
              'hocKyDuKien': hocKyLuu,
              'tenKichBan': tenKichBan.isEmpty ? defaultName : tenKichBan,
              'cpaHienTai': double.parse(_currentCpa.toStringAsFixed(2)),
              'cpaDuKien': double.parse(projectedCpa.toStringAsFixed(2)),
              'gpaMoPhong': double.parse(simGpa.toStringAsFixed(2)),
              'cpaMucTieu': 2.50,
              'tinChiTichLuyDuKien': projectedEarned,
              'tinChiNoDuKien': _currentCreditsDebt,
              'chiTietMon': _simSemesters.map((e) => e.toJson()).toList(),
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

    if (!isSemesterGpaRecord) {
      Navigator.pushReplacementNamed(
        context,
        '/mo-phong/hoc-ky',
        arguments: record,
      );
      return;
    }

    final restoredSems = <_TichLuySemesterItem>[];
    for (final item in parsedList) {
      if (item is Map) {
        final m = _asMap(item);
        restoredSems.add(
          _TichLuySemesterItem(
            semesterOrder:
                int.tryParse(m['semesterOrder']?.toString() ?? '1') ?? 1,
            maHocKy: m['maHocKy']?.toString(),
            tenHienThi: (m['tenHienThi'] ?? 'Học kỳ').toString(),
            isLocked: m['isLocked'] == true,
            baseCredits: int.tryParse(m['baseCredits']?.toString() ?? '0') ?? 0,
            baseGpa: double.tryParse(m['baseGpa']?.toString() ?? ''),
            baseCpa: double.tryParse(m['baseCpa']?.toString() ?? ''),
            simGpa: double.tryParse(m['simGpa']?.toString() ?? ''),
            simCredits: int.tryParse(m['simCredits']?.toString() ?? '12') ?? 12,
          ),
        );
      }
    }
    setState(() => _simSemesters = restoredSems);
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
    final baseTotalCredits = _currentCreditsEarned + _currentCreditsDebt;
    double semSimPoints4 = 0;
    int semSimCredits = 0;
    for (final s in _simSemesters) {
      if (!s.isLocked && s.simGpa != null && s.simCredits > 0) {
        semSimPoints4 += s.simGpa! * s.simCredits;
        semSimCredits += s.simCredits;
      }
    }
    final semSimGpa = semSimCredits > 0 ? semSimPoints4 / semSimCredits : 0.0;
    final semTotalCredits = baseTotalCredits + semSimCredits;
    final semProjectedCpa = semTotalCredits > 0
        ? ((_currentCpa * baseTotalCredits) + semSimPoints4) / semTotalCredits
        : _currentCpa;
    final semProjectedEarned = _currentCreditsEarned + semSimCredits;
    final deltaCpa = semProjectedCpa - _currentCpa;

    return AppLayout(
      title: 'Mô phỏng theo điểm tích lũy',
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
                        const Text(
                          'Kỳ đã chốt được khóa; nhập GPA & tín chỉ cho các kỳ chưa chốt.',
                          style: TextStyle(color: _textMuted, fontSize: 12.5),
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (_simSemesters.isNotEmpty)
                              FilledButton.icon(
                                onPressed: _savingHistory
                                    ? null
                                    : () => _saveSimulation(
                                        projectedCpa: semProjectedCpa,
                                        simGpa: semSimGpa,
                                        projectedEarned: semProjectedEarned,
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
                            value: semProjectedCpa.toStringAsFixed(2),
                            sub: deltaStr,
                            color: deltaCpa >= 0 ? _accentMint : _accentDanger,
                          ),
                          _MetricTile(
                            title: 'GPA mô phỏng',
                            value: semSimGpa.toStringAsFixed(2),
                            sub: '$semSimCredits TC',
                            color: _accentGold,
                          ),
                          _MetricTile(
                            title: 'Tín chỉ tích lũy dự kiến',
                            value: '$semProjectedEarned TC',
                            sub: 'Gốc: $_currentCreditsEarned TC',
                            color: _accentMint,
                          ),
                          _MetricTile(
                            title: 'Tín chỉ nợ dự kiến',
                            value: '$_currentCreditsDebt TC',
                            sub: 'Gốc: $_currentCreditsDebt TC',
                            color: _currentCreditsDebt > 0
                                ? _accentDanger
                                : _textLight,
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  _buildSemesterGpaSection(),
                ],
              ),
      ),
    );
  }

  Widget _buildSemesterGpaSection() {
    double runningPoints4 = 0;
    int runningCredits = 0;
    final rows = <Widget>[];

    for (int i = 0; i < _simSemesters.length; i++) {
      final sem = _simSemesters[i];
      if (sem.isLocked) {
        final gpaVal = sem.baseGpa ?? 0.0;
        final tcVal = sem.baseCredits > 0 ? sem.baseCredits : sem.simCredits;
        runningPoints4 += gpaVal * tcVal;
        runningCredits += tcVal;
      } else if (sem.simGpa != null && sem.simCredits > 0) {
        runningPoints4 += sem.simGpa! * sem.simCredits;
        runningCredits += sem.simCredits;
      }

      final runningCpa = runningCredits > 0
          ? runningPoints4 / runningCredits
          : 0.0;

      rows.add(
        Container(
          key: ValueKey('sem_gpa_${sem.semesterOrder}_${sem.maHocKy ?? i}'),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: sem.isLocked ? _cardLocked : _cardEmerald,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _borderEmerald),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      sem.tenHienThi,
                      style: const TextStyle(
                        color: _textLight,
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                  ),
                  if (sem.isLocked) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _cardElevated,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _accentGold),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.lock_rounded,
                            size: 12,
                            color: _accentGold,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Đã chốt - Khóa',
                            style: TextStyle(
                              color: _accentGold,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      initialValue: sem.isLocked
                          ? (sem.baseGpa?.toStringAsFixed(2) ?? '0.00')
                          : (sem.simGpa?.toString() ?? ''),
                      enabled: !sem.isLocked,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      style: TextStyle(
                        color: sem.isLocked ? _textMuted : _textLight,
                      ),
                      decoration: InputDecoration(
                        labelText: 'GPA kỳ (thang 4)',
                        labelStyle: const TextStyle(
                          color: _textMuted,
                          fontSize: 12,
                        ),
                        isDense: true,
                        filled: true,
                        fillColor: sem.isLocked
                            ? _bgDarkEmerald
                            : _cardElevated,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: _borderEmerald),
                        ),
                      ),
                      onChanged: sem.isLocked
                          ? null
                          : (v) {
                              final cleaned = v.replaceAll(',', '.').trim();
                              final parsed = double.tryParse(cleaned);
                              setState(() {
                                sem.simGpa = parsed == null
                                    ? null
                                    : parsed.clamp(0.0, 4.0).toDouble();
                              });
                            },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      initialValue: sem.simCredits.toString(),
                      enabled: !sem.isLocked,
                      keyboardType: TextInputType.number,
                      style: TextStyle(
                        color: sem.isLocked ? _textMuted : _textLight,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Số tín chỉ kỳ',
                        labelStyle: const TextStyle(
                          color: _textMuted,
                          fontSize: 12,
                        ),
                        isDense: true,
                        filled: true,
                        fillColor: sem.isLocked
                            ? _bgDarkEmerald
                            : _cardElevated,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: _borderEmerald),
                        ),
                      ),
                      onChanged: sem.isLocked
                          ? null
                          : (v) {
                              final tc = int.tryParse(v.trim());
                              setState(() {
                                sem.simCredits = (tc != null && tc > 0)
                                    ? tc
                                    : 0;
                              });
                            },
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
                    'CPA tích lũy sau kỳ này: ${runningCpa.toStringAsFixed(2)}',
                    style: const TextStyle(
                      color: _accentMint,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                    ),
                  ),
                  Text(
                    'Tín chỉ lũy kế: $runningCredits TC',
                    style: const TextStyle(
                      color: _textLight,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          runAlignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            const Text(
              'KẾT QUẢ CHẠY THEO TỪNG HỌC KỲ',
              style: TextStyle(
                color: _accentMint,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
            TextButton.icon(
              onPressed: () => _loadData(),
              icon: const Icon(
                Icons.restore_rounded,
                size: 16,
                color: _accentMint,
              ),
              label: const Text(
                'Đặt lại các kỳ chưa chốt',
                style: TextStyle(color: _accentMint, fontSize: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ...rows,
      ],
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
