import 'dart:convert';

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';
import '../layout/layout.dart';

class ThoiKhoaBieuPage extends StatefulWidget {
  const ThoiKhoaBieuPage({super.key});

  @override
  State<ThoiKhoaBieuPage> createState() => _ThoiKhoaBieuPageState();
}

class _ThoiKhoaBieuPageState extends State<ThoiKhoaBieuPage> {
  static const int _port = 8080;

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
  static const Color _textLight = Color(0xFFECFDF5);
  static const Color _textMuted = Color(0xFFA7F3D0);

  bool _loading = true;
  String? _error;
  List _items = [];
  String? _selectedHocKy;
  String? _loadedMssv;
  bool _isFallbackFromGrades = false;

  Map<String, dynamic> _asMap(dynamic item) {
    final map = <String, dynamic>{};
    if (item is Map) {
      item.forEach((k, v) => map[k.toString()] = v);
    }
    return map;
  }

  @override
  void initState() {
    super.initState();
    AuthSession.instance.addListener(_onSessionChanged);
    _taiThoiKhoaBieu();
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
        _items = [];
        _selectedHocKy = null;
        _loading = false;
        _error = 'Vui lòng đăng nhập bằng tài khoản sinh viên để xem thời khóa biểu.';
      });
      return;
    }
    if (currentMssv != _loadedMssv) {
      _taiThoiKhoaBieu();
    }
  }

  Future<void> _taiThoiKhoaBieu() async {
    final mssv = (AuthSession.instance.userCode ?? '').trim();
    if (mssv.isEmpty) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Vui lòng đăng nhập bằng tài khoản sinh viên để xem thời khóa biểu.';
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
          .get(Uri.parse('$_apiBase/thoi-khoa-bieu/sinh-vien/$mssv'))
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final decoded = _asMap(jsonDecode(res.body));
        final rawList = (decoded['data'] ?? decoded['schedule']) as List? ?? [];
        final parsed = [];
        for (final e in rawList) {
          if (e is Map) {
            parsed.add(_asMap(e));
          }
        }

        if (parsed.isNotEmpty) {
          _applyScheduleList(mssv, parsed, true);
          return;
        }
      }

      // Fallback: lấy các môn trạng thái DangHoc từ bảng điểm nếu chưa có dữ liệu lịch học
      final gradeRes = await http
          .get(Uri.parse('$_apiBase/sinhvien/$mssv/bang-diem'))
          .timeout(const Duration(seconds: 10));

      if (gradeRes.statusCode == 200) {
        final gradeBody = _asMap(jsonDecode(gradeRes.body));
        final gradesRaw = gradeBody['grades'] as List? ?? [];
        final grades = [];
        for (final item in gradesRaw) {
          if (item is Map) {
            final g = _asMap(item);
            if ((g['TrangThaiMon']?.toString() ?? '') == 'DangHoc') {
              grades.add({
                'maHocKy': g['MaHocKy'],
                'maMonHoc': g['MaMonHoc'],
                'tenMonHoc': g['TenMonHoc'],
                'soTinChi': g['SoTinChi'],
                'maLopHocPhan': g['MaLopHocPhan'] ?? g['MaMonHoc'],
                'lichHoc': g['LichHoc'] ?? 'Chưa xếp lịch',
                'phongHoc': g['PhongHoc'] ?? 'Đang cập nhật',
                'tenGiangVien': g['TenGiangVien'] ?? 'Đang cập nhật',
              });
            }
          }
        }

        _applyScheduleList(mssv, grades, false);
      } else {
        throw Exception('HTTP ${res.statusCode}');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Không thể tải thời khóa biểu: $e';
      });
    }
  }

  void _applyScheduleList(String mssv, List list, bool fromApi) {
    final hocKySet = <String>{};
    for (final item in list) {
      final m = _asMap(item);
      final hk = (m['maHocKy'] ?? m['MaHocKy'])?.toString().trim();
      if (hk != null && hk.isNotEmpty) hocKySet.add(hk);
    }

    String? nextHocKy = _selectedHocKy;
    if (nextHocKy == null || !hocKySet.contains(nextHocKy)) {
      nextHocKy = hocKySet.isNotEmpty ? hocKySet.first : null;
    }

    if (!mounted) return;
    setState(() {
      _loadedMssv = mssv;
      _items = list;
      _isFallbackFromGrades = !fromApi;
      _selectedHocKy = nextHocKy;
      _loading = false;
    });
  }

  void _handleNav(BuildContext context, int index) {
    const routes = [
      '/',
      '/tra-cuu-nganh',
      '/mo-phong',
      '/thoi-khoa-bieu',
      '/canh-bao-hoc-phan',
    ];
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
    final hocKyCodes = <String>{};
    for (final item in _items) {
      final m = _asMap(item);
      final hk = (m['maHocKy'] ?? m['MaHocKy'])?.toString().trim();
      if (hk != null && hk.isNotEmpty) hocKyCodes.add(hk);
    }

    final filteredItems = [];
    for (final item in _items) {
      final m = _asMap(item);
      final hk = (m['maHocKy'] ?? m['MaHocKy'])?.toString().trim();
      if (_selectedHocKy == null || hk == _selectedHocKy) {
        filteredItems.add(m);
      }
    }

    return AppLayout(
      title: 'Thời khóa biểu sinh viên',
      currentIndex: 3,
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
                        onPressed: _taiThoiKhoaBieu,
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
            : RefreshIndicator(
                color: _accentMint,
                backgroundColor: _cardEmerald,
                onRefresh: _taiThoiKhoaBieu,
                child: ListView(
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
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        runAlignment: WrapAlignment.center,
                        spacing: 12,
                        runSpacing: 10,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.calendar_month_rounded,
                                color: _accentMint,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'SV: ${AuthSession.instance.userCode ?? ''}',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: _textLight,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (hocKyCodes.isNotEmpty)
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                const Text(
                                  'Học kỳ:',
                                  style: TextStyle(
                                    color: _textMuted,
                                    fontWeight: FontWeight.w600,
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
                                    child: DropdownButton<String>(
                                      value: _selectedHocKy,
                                      dropdownColor: _cardElevated,
                                      style: const TextStyle(
                                        color: _textLight,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      iconEnabledColor: _accentMint,
                                      items: [
                                        for (final hk in hocKyCodes)
                                          DropdownMenuItem<String>(
                                            value: hk,
                                            child: Text('Học kỳ $hk'),
                                          ),
                                      ],
                                      onChanged: (v) =>
                                          setState(() => _selectedHocKy = v),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    if (_isFallbackFromGrades) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _cardElevated,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _accentGold),
                        ),
                        child: const Text(
                          'Đang hiển thị dữ liệu dự phòng từ bảng điểm do API thời khóa biểu chưa trả về bản ghi.',
                          style: TextStyle(color: _accentGold, fontSize: 12),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    if (filteredItems.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: _cardEmerald,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: _borderEmerald),
                        ),
                        child: const Center(
                          child: Text(
                            'Chưa có lịch học nào cho học kỳ này.',
                            style: TextStyle(color: _textMuted),
                          ),
                        ),
                      )
                    else
                      for (final rawItem in filteredItems) ...[
                        Builder(
                          builder: (_) {
                            final item = _asMap(rawItem);
                            final tenMon =
                                item['tenMonHoc'] ?? item['TenMonHoc'] ?? '';
                            final maMon =
                                item['maMonHoc'] ?? item['MaMonHoc'] ?? '';
                            final maLhp =
                                item['maLopHocPhan'] ??
                                item['MaLopHocPhan'] ??
                                '-';
                            final tenNhom =
                                item['tenNhom'] ?? item['TenNhom'] ?? '';
                            final tinChi =
                                item['soTinChi'] ?? item['SoTinChi'] ?? 0;
                            final lichHoc =
                                item['lichHoc'] ??
                                item['LichHoc'] ??
                                'Chưa xếp lịch';
                            final phongHoc =
                                item['phongHoc'] ??
                                item['PhongHoc'] ??
                                'Đang cập nhật';
                            final giangVien =
                                item['tenGiangVien'] ??
                                item['TenGiangVien'] ??
                                'Đang cập nhật';

                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: _cardEmerald,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: _borderEmerald),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 118,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _cardElevated,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: _accentMint),
                                      ),
                                      child: Text(
                                        '$lichHoc',
                                        style: const TextStyle(
                                          color: _accentMint,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '$tenMon ($maMon)',
                                          style: const TextStyle(
                                            color: _textLight,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14.5,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Lớp HP: $maLhp${tenNhom.toString().isNotEmpty ? ' • $tenNhom' : ''} • $tinChi TC',
                                          style: const TextStyle(
                                            color: _textMuted,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Phòng: $phongHoc • GV: $giangVien',
                                          style: const TextStyle(
                                            color: _accentGold,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                  ],
                ),
              ),
      ),
    );
  }
}
