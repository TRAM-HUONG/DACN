import 'dart:convert';

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';
import '../layout/layout.dart';

class MoPhongPage extends StatefulWidget {
  const MoPhongPage({super.key});

  @override
  State<MoPhongPage> createState() => _MoPhongPageState();
}

class _MoPhongPageState extends State<MoPhongPage> {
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
  static const Color _borderEmerald = Color(0xFF397A64);
  static const Color _accentMint = Color(0xFF6EE7B7);
  static const Color _accentGold = Color(0xFFFCD34D);
  static const Color _accentDanger = Color(0xFFFCA5A5);
  static const Color _textLight = Color(0xFFECFDF5);
  static const Color _textMuted = Color(0xFFA7F3D0);

  bool _loading = true;
  bool _showHistoryPanel = false;
  String? _error;
  String? _loadedMssv;

  double _currentCpa = 0;
  double _currentGpa = 0;
  int _currentCreditsEarned = 0;
  int _currentCreditsDebt = 0;
  String _currentRank = 'Chưa xếp loại';
  String? _latestSemesterCode;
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
    _loadOverview();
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
        _historyItems = [];
        _loading = false;
        _error =
            'Vui lòng đăng nhập bằng tài khoản sinh viên để mô phỏng điểm.';
      });
      return;
    }
    if (mssv != _loadedMssv) {
      _loadOverview();
    }
  }

  Future<void> _loadOverview() async {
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
        final rawHistory = (body['history'] as List<dynamic>?) ?? [];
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
          _historyItems = historyList;
          _loading = false;
        });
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

  void _openHistoryRecord(Map<String, dynamic> record) {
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

    Navigator.pushNamed(
      context,
      isSemesterGpaRecord ? '/mo-phong/tich-luy' : '/mo-phong/hoc-ky',
      arguments: record,
    );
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
    return AppLayout(
      title: 'Mô phỏng kết quả học tập',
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
                        onPressed: _loadOverview,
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
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _cardEmerald,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _borderEmerald),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'CHỌN CHẾ ĐỘ MÔ PHỎNG',
                          style: TextStyle(
                            color: _accentMint,
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 14),
                        LayoutBuilder(
                          builder: (context, box) {
                            final isRow = box.maxWidth >= 680;
                            final btnHocKy = _ModeEntryCard(
                              icon: Icons.menu_book_rounded,
                              title: 'Theo điểm học kỳ',
                              subtitle: 'Chọn học kỳ dự kiến, nhập điểm GK/CK từng môn và tính CPA mục tiêu.',
                              accentColor: _accentMint,
                              onTap: () => Navigator.pushNamed(
                                context,
                                '/mo-phong/hoc-ky',
                              ),
                            );
                            final btnTichLuy = _ModeEntryCard(
                              icon: Icons.trending_up_rounded,
                              title: 'Theo điểm tích lũy',
                              subtitle: 'Khóa các kỳ đã chốt, nhập GPA & tín chỉ các kỳ chưa chốt để xem CPA lũy kế.',
                              accentColor: _accentGold,
                              onTap: () => Navigator.pushNamed(
                                context,
                                '/mo-phong/tich-luy',
                              ),
                            );

                            if (isRow) {
                              return Row(
                                children: [
                                  Expanded(child: btnHocKy),
                                  const SizedBox(width: 12),
                                  Expanded(child: btnTichLuy),
                                ],
                              );
                            }
                            return Column(
                              children: [
                                btnHocKy,
                                const SizedBox(height: 12),
                                btnTichLuy,
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton.icon(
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
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            (rec['TenKichBan'] ??
                                                    'Kịch bản HK dự kiến ${rec['HocKyDuKien'] ?? ''}')
                                                .toString(),
                                            style: const TextStyle(
                                              color: _textLight,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Kỳ ${rec['HocKyDuKien'] ?? ''} • ${rec['SoMonMoPhong'] ?? 0} mục',
                                          style: const TextStyle(
                                            color: _textMuted,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'GPA: ${rec['GpaMoPhong'] ?? '-'} • CPA dự kiến: ${rec['CpaDuKien'] ?? '-'} (gốc ${rec['CpaHienTai'] ?? '-'}) • TC tích lũy: ${rec['TinChiTichLuyDuKien'] ?? 0} • TC nợ: ${rec['TinChiNoDuKien'] ?? 0}',
                                      style: const TextStyle(
                                        color: _accentMint,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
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
                                              _openHistoryRecord(_asMap(rec)),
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
                ],
              ),
      ),
    );
  }
}

class _ModeEntryCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color accentColor;
  final VoidCallback onTap;

  const _ModeEntryCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _MoPhongPageState._cardElevated,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: accentColor.withOpacity(0.75)),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _MoPhongPageState._bgDarkEmerald,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accentColor.withOpacity(0.5)),
                ),
                child: Icon(icon, color: accentColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: accentColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: _MoPhongPageState._textLight,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.arrow_forward_rounded, color: accentColor),
            ],
          ),
        ),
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
