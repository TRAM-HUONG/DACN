import 'dart:convert';

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';
import '../layout/layout.dart';

class CanhBaoHocPhanPage extends StatefulWidget {
  const CanhBaoHocPhanPage({super.key});

  @override
  State<CanhBaoHocPhanPage> createState() => _CanhBaoHocPhanPageState();
}

class _CanhBaoHocPhanPageState extends State<CanhBaoHocPhanPage> {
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
  static const Color _accentDanger = Color(0xFFFCA5A5);
  static const Color _textLight = Color(0xFFECFDF5);
  static const Color _textMuted = Color(0xFFA7F3D0);

  bool _loading = true;
  String? _error;
  String? _loadedMssv;
  String? _selectedHocKy;
  int _activeSection = 0; // 0: Hoc phan, 1: Thu CVHT, 2: CTSV & Ngoai hoc vu

  List _semesters = [];
  List _courseRisks = [];
  List _courseAlerts = [];
  List _advisorLetters = [];
  List _studentAffairsAlerts = [];

  Map<String, dynamic> _asMap(dynamic item) {
    final map = <String, dynamic>{};
    if (item is Map) {
      item.forEach((k, v) => map[k.toString()] = v);
    }
    return map;
  }

  List _toMapList(dynamic raw) {
    final list = [];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          list.add(_asMap(item));
        }
      }
    }
    return list;
  }

  @override
  void initState() {
    super.initState();
    AuthSession.instance.addListener(_onSessionChanged);
    _loadData();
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
        _courseRisks = [];
        _courseAlerts = [];
        _advisorLetters = [];
        _studentAffairsAlerts = [];
        _loading = false;
        _error = 'Vui lòng đăng nhập bằng tài khoản sinh viên để xem cảnh báo.';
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
        _error = 'Vui lòng đăng nhập bằng tài khoản sinh viên để xem cảnh báo.';
      });
      return;
    }

    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final query = _selectedHocKy != null && _selectedHocKy!.isNotEmpty
          ? '?maHocKy=${Uri.encodeComponent(_selectedHocKy!)}'
          : '';
      final res = await http
          .get(Uri.parse('$_apiBase/canh-bao/sinh-vien/$mssv$query'))
          .timeout(const Duration(seconds: 10));

      final body = _asMap(jsonDecode(res.body));
      if (res.statusCode == 200 && body['success'] == true) {
        if (!mounted) return;
        setState(() {
          _loadedMssv = mssv;
          _semesters = _toMapList(body['semesters']);
          _courseRisks = _toMapList(body['courseRisks']);
          _courseAlerts = _toMapList(body['courseAlerts']);
          _advisorLetters = _toMapList(body['advisorLetters']);
          _studentAffairsAlerts = _toMapList(body['studentAffairsAlerts']);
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
        _error = 'Không thể tải dữ liệu cảnh báo: $e';
      });
    }
  }

  Future<void> _updateStatus(int maCanhBao, {bool? daDoc, bool? daXuLy}) async {
    final mssv = (AuthSession.instance.userCode ?? '').trim();
    if (mssv.isEmpty) return;

    try {
      final res = await http
          .patch(
            Uri.parse('$_apiBase/canh-bao/$maCanhBao/trang-thai'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'maSinhVien': mssv,
              if (daDoc != null) 'daDoc': daDoc,
              if (daXuLy != null) 'daXuLy': daXuLy,
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        await _loadData();
      }
    } catch (_) {}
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
    final semesterCodes = <String>[];
    for (final s in _semesters) {
      final code = _asMap(s)['MaHocKy']?.toString().trim();
      if (code != null && code.isNotEmpty && !semesterCodes.contains(code)) {
        semesterCodes.add(code);
      }
    }

    return AppLayout(
      title: 'Cảnh báo học phần & thông báo',
      currentIndex: 4,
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
            : RefreshIndicator(
                color: _accentMint,
                backgroundColor: _cardEmerald,
                onRefresh: _loadData,
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 16,
                  ),
                  children: [
                    _buildFilterBar(semesterCodes),
                    const SizedBox(height: 12),
                    _buildSectionTabs(),
                    const SizedBox(height: 14),
                    if (_activeSection == 0) _buildCourseSection(),
                    if (_activeSection == 1)
                      _buildMessageSection(
                        items: _advisorLetters,
                        emptyText: 'Chưa có thư hoặc lời dặn cảnh báo từ Cố vấn học tập.',
                        isAdvisor: true,
                      ),
                    if (_activeSection == 2)
                      _buildMessageSection(
                        items: _studentAffairsAlerts,
                        emptyText: 'Không có cảnh báo từ Công tác sinh viên hoặc vấn đề ngoài học vụ.',
                        isAdvisor: false,
                      ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildFilterBar(List<String> semesterCodes) {
    return Container(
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
              const Icon(Icons.warning_amber_rounded, color: _accentGold),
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
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Học kỳ:',
                style: TextStyle(
                  color: _textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: _cardElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _accentMint),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(
                    value: _selectedHocKy,
                    dropdownColor: _cardElevated,
                    style: const TextStyle(
                      color: _textLight,
                      fontWeight: FontWeight.w700,
                    ),
                    iconEnabledColor: _accentMint,
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Tất cả học kỳ'),
                      ),
                      for (final code in semesterCodes)
                        DropdownMenuItem<String?>(
                          value: code,
                          child: Text('Học kỳ $code'),
                        ),
                    ],
                    onChanged: (val) {
                      setState(() => _selectedHocKy = val);
                      _loadData();
                    },
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTabs() {
    final totalCourse = _courseRisks.length + _courseAlerts.length;
    final tabs = [
      (label: 'Cảnh báo học phần', count: totalCourse),
      (label: 'Thư CVHT', count: _advisorLetters.length),
      (label: 'CTSV & Ngoài học vụ', count: _studentAffairsAlerts.length),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (int i = 0; i < tabs.length; i++)
          ChoiceChip(
            selected: _activeSection == i,
            selectedColor: _accentMint,
            backgroundColor: _cardEmerald,
            side: BorderSide(
              color: _activeSection == i ? _accentMint : _borderEmerald,
            ),
            label: Text(
              '${tabs[i].label} (${tabs[i].count})',
              style: TextStyle(
                color: _activeSection == i ? _bgDarkEmerald : _textLight,
                fontWeight: FontWeight.w700,
              ),
            ),
            onSelected: (_) => setState(() => _activeSection = i),
          ),
      ],
    );
  }

  Widget _buildCourseSection() {
    if (_courseRisks.isEmpty && _courseAlerts.isEmpty) {
      return _emptyCard(
        'Không có môn học hoặc cảnh báo học phần nào cần lưu ý.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_courseRisks.isNotEmpty) ...[
          const Text(
            'MÔN HỌC RỚT / CÓ NGUY CƠ RỚT MÔN',
            style: TextStyle(
              color: _textLight,
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 8),
          for (final raw in _courseRisks) ...[
            Builder(
              builder: (_) {
                final item = _asMap(raw);
                final isFailed = item['isFailed'] == true;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _cardEmerald,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isFailed ? _accentDanger : _accentGold,
                    ),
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
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: Text(
                              '${item['tenMonHoc'] ?? ''} (${item['maMonHoc'] ?? ''})',
                              style: const TextStyle(
                                color: _textLight,
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                              ),
                            ),
                          ),
                          Text(
                            'HK ${item['maHocKy'] ?? ''} • ${item['soTinChi'] ?? 0} TC',
                            style: const TextStyle(
                              color: _textMuted,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${item['riskReason'] ?? ''}',
                        style: TextStyle(
                          color: isFailed ? _accentDanger : _accentGold,
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'GK: ${item['diemGiuaKy'] ?? '-'} • CK: ${item['diemCuoiKy'] ?? '-'} • TK: ${item['diemTongKet'] ?? '-'} • Tỷ lệ: ${item['tyLeGiuaKy'] ?? 30}%/${item['tyLeCuoiKy'] ?? 70}%',
                        style: const TextStyle(color: _textMuted, fontSize: 12),
                      ),
                      if (item['maMonTienQuyet'] != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Môn tiên quyết liên quan: ${item['maMonTienQuyet']}',
                          style: const TextStyle(
                            color: _accentMint,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ],
        ],
        if (_courseAlerts.isNotEmpty) ...[
          const SizedBox(height: 6),
          const Text(
            'BẢN GHI CẢNH BÁO HỌC TẬP THEO HỌC KỲ',
            style: TextStyle(
              color: _textLight,
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 8),
          for (final raw in _courseAlerts) _buildAlertCard(_asMap(raw)),
        ],
      ],
    );
  }

  Widget _buildMessageSection({
    required List items,
    required String emptyText,
    required bool isAdvisor,
  }) {
    if (items.isEmpty) {
      return _emptyCard(emptyText);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final raw in items)
          _buildAlertCard(_asMap(raw), isAdvisor: isAdvisor),
      ],
    );
  }

  Widget _buildAlertCard(Map<String, dynamic> item, {bool isAdvisor = false}) {
    final id = (item['maCanhBao'] as num?)?.toInt() ?? 0;
    final daDoc = item['daDoc'] == true;
    final daXuLy = item['daXuLy'] == true;
    final title = (item['tieuDe'] ?? '').toString().trim();
    final muc = (item['mucCanhBao'] ?? '').toString().trim();
    final sender = (item['tenNguoiGui'] ?? '').toString().trim();
    final phanLoai = (item['phanLoaiVanDe'] ?? '').toString().trim();
    final monHoc = item['maMonHoc'];

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardEmerald,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: daXuLy ? _borderEmerald : _accentGold),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (muc.isNotEmpty)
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
                  child: Text(
                    muc,
                    style: const TextStyle(
                      color: _accentGold,
                      fontWeight: FontWeight.w700,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              if (phanLoai.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _cardElevated,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _accentMint),
                  ),
                  child: Text(
                    phanLoai,
                    style: const TextStyle(
                      color: _accentMint,
                      fontWeight: FontWeight.w600,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              Text(
                daXuLy ? '• Đã xử lý' : (daDoc ? '• Đã đọc' : '• Chưa đọc'),
                style: TextStyle(
                  color: daXuLy ? _accentMint : _accentDanger,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title.isNotEmpty ? title : muc,
            style: const TextStyle(
              color: _textLight,
              fontWeight: FontWeight.w800,
              fontSize: 14.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Người gửi: $sender${item['maHocKy'] != null && item['maHocKy'].toString().isNotEmpty ? ' • HK ${item['maHocKy']}' : ''}${monHoc != null ? ' • Môn: $monHoc' : ''}',
            style: const TextStyle(color: _textMuted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Text(
            '${item['lyDo'] ?? ''}',
            style: const TextStyle(
              color: _textLight,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          if (id > 0) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!daDoc)
                  OutlinedButton(
                    onPressed: () => _updateStatus(id, daDoc: true),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _accentMint,
                      side: const BorderSide(color: _accentMint),
                    ),
                    child: const Text('Đánh dấu đã đọc'),
                  ),
                FilledButton(
                  onPressed: () =>
                      _updateStatus(id, daDoc: true, daXuLy: !daXuLy),
                  style: FilledButton.styleFrom(
                    backgroundColor: daXuLy ? _cardElevated : _accentMint,
                    foregroundColor: daXuLy ? _textLight : _bgDarkEmerald,
                  ),
                  child: Text(daXuLy ? 'Mở lại xử lý' : 'Đánh dấu đã xử lý'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _emptyCard(String text) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _cardEmerald,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderEmerald),
      ),
      child: Center(
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: _textMuted),
        ),
      ),
    );
  }
}
