import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';
import '../services/socket_service.dart';

class ParentWarningsPage extends StatefulWidget {
  final Map<String, dynamic>? userData;
  final String? initialStudentMssv;
  final String? initialStudentName;

  const ParentWarningsPage({
    super.key,
    this.userData,
    this.initialStudentMssv,
    this.initialStudentName,
  });

  @override
  State<ParentWarningsPage> createState() => _ParentWarningsPageState();
}

class _ParentWarningsPageState extends State<ParentWarningsPage> {
  static const String _baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://dacn-onwe.onrender.com',
  );

  bool _isLoading = true;
  String? _error;
  List<dynamic> _children = [];
  List<dynamic> _unifiedItems = [];
  String _selectedMssv = '';
  String _selectedSource = 'ALL'; // ALL | LECTURER | ADVISOR
  StreamSubscription? _notifSub;

  String get _maPhuHuynh {
    final ud = widget.userData ?? const <String, dynamic>{};
    final fromUserData =
        (ud['maNguoiDung'] ??
                ud['MaNguoiDung'] ??
                ud['tenDangNhap'] ??
                ud['TenDangNhap'] ??
                '')
            .toString()
            .trim();
    if (fromUserData.isNotEmpty) return fromUserData;
    return (AuthSession.instance.userCode ?? '').toString().trim();
  }

  @override
  void initState() {
    super.initState();
    _selectedMssv = (widget.initialStudentMssv ?? '').trim();
    _fetchUnifiedFeed();
    _bindSocket();
  }

  void _bindSocket() {
    if (_maPhuHuynh.isNotEmpty) {
      SocketService.instance.connect(_maPhuHuynh);
    }
    _notifSub?.cancel();
    _notifSub = SocketService.instance.onNotification.listen((data) {
      if (!mounted) return;
      _fetchUnifiedFeed(silent: true);
      final mapData = data is Map ? data : const {};
      final title = (mapData['title'] ?? 'Thông báo học vụ mới').toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('🔔 $title'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF1E3A8A),
        ),
      );
    });
  }

  @override
  void dispose() {
    _notifSub?.cancel();
    super.dispose();
  }

  Future<void> _fetchUnifiedFeed({bool silent = false}) async {
    if (_maPhuHuynh.isEmpty) {
      setState(() {
        _isLoading = false;
        _error = 'Không xác định được mã tài khoản phụ huynh.';
      });
      return;
    }

    if (!silent) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final encodedId = Uri.encodeComponent(_maPhuHuynh);
      final warningsUri = Uri.parse(
        '$_baseUrl/api/phu-huynh/$encodedId/canh-bao',
      );
      final noticesUri = Uri.parse(
        '$_baseUrl/api/phu-huynh/$encodedId/thong-bao',
      );

      final responses = await Future.wait([
        http.get(warningsUri).timeout(const Duration(seconds: 12)),
        http.get(noticesUri).timeout(const Duration(seconds: 12)),
      ]);

      final warnRes = responses[0];
      final noticeRes = responses[1];

      Map<String, dynamic> warnData = warnRes.statusCode == 200
          ? (jsonDecode(warnRes.body) as Map<String, dynamic>)
          : <String, dynamic>{};
      Map<String, dynamic> noticeData = noticeRes.statusCode == 200
          ? (jsonDecode(noticeRes.body) as Map<String, dynamic>)
          : <String, dynamic>{};

      // Fallback sang /dashboard nếu endpoint riêng chưa có hoặc trả 404
      if ((warnRes.statusCode == 404 || noticeRes.statusCode == 404) &&
          warnRes.statusCode != 200 &&
          noticeRes.statusCode != 200) {
        final dashUri = Uri.parse(
          '$_baseUrl/api/phu-huynh/$encodedId/dashboard',
        );
        final dashRes = await http
            .get(dashUri)
            .timeout(const Duration(seconds: 12));
        if (dashRes.statusCode == 200) {
          final dashJson = jsonDecode(dashRes.body) as Map<String, dynamic>;
          final active = dashJson['activeStudent'];
          final childrenFromDash = dashJson['children'] is List
              ? (dashJson['children'] as List)
              : (active is Map ? [active] : []);
          warnData = {
            'children': childrenFromDash,
            'warnings': dashJson['warnings'] ?? [],
          };
          noticeData = {
            'children': childrenFromDash,
            'notices': dashJson['notices'] ?? [],
          };
        } else {
          if (!mounted) return;
          setState(() {
            _isLoading = false;
            _error =
                'Lỗi tải dữ liệu thông báo & cảnh báo từ máy chủ (HTTP ${dashRes.statusCode}).';
          });
          return;
        }
      } else if (warnRes.statusCode != 200 && noticeRes.statusCode != 200) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _error = 'Lỗi tải dữ liệu thông báo & cảnh báo từ máy chủ.';
        });
        return;
      }

      final childrenList =
          (warnData['children'] is List &&
              (warnData['children'] as List).isNotEmpty)
          ? (warnData['children'] as List)
          : ((noticeData['children'] as List?) ?? []);

      final rawWarnings = (warnData['warnings'] as List?) ?? [];
      final rawNotices = (noticeData['notices'] as List?) ?? [];

      final List merged = [];

      for (final w in rawWarnings) {
        final m = Map<String, dynamic>.from(w as Map);
        final senderRole = (m['VaiTroNguoiGui'] ?? m['SenderRole'] ?? '')
            .toString()
            .trim();
        final warningType = (m['LoaiCanhBao'] ?? '').toString().trim();
        final isAdvisor =
            senderRole == 'CoVanHocTap' ||
            warningType == 'ThuCoVanHocTap' ||
            warningType == 'CanhBaoDiemSo' ||
            warningType == 'CanhBaoHocTap';
        merged.add({
          ...m,
          '_kind': 'WARNING',
          '_sourceGroup': isAdvisor ? 'ADVISOR' : 'LECTURER',
          '_senderBadge': isAdvisor ? 'Cố vấn học tập gửi' : 'Giảng viên gửi',
          '_sortTime': (m['NgayTao'] ?? m['NgayGui'] ?? '').toString(),
        });
      }

      for (final n in rawNotices) {
        final m = Map<String, dynamic>.from(n as Map);
        final senderRole = (m['VaiTroNguoiGui'] ?? m['SenderRole'] ?? '')
            .toString()
            .trim();
        final isAdvisor = senderRole == 'CoVanHocTap';
        merged.add({
          ...m,
          '_kind': 'NOTICE',
          '_sourceGroup': isAdvisor ? 'ADVISOR' : 'LECTURER',
          '_senderBadge': isAdvisor
              ? 'Thông báo từ Cố vấn học tập'
              : 'Thông báo từ Giảng viên',
          '_sortTime': (m['NgayGui'] ?? m['NgayTao'] ?? '').toString(),
        });
      }

      merged.sort(
        (a, b) => (b['_sortTime'] ?? '').toString().compareTo(
          (a['_sortTime'] ?? '').toString(),
        ),
      );

      if (!mounted) return;
      setState(() {
        _children = childrenList;
        _unifiedItems = merged;
        if (_selectedMssv.isNotEmpty &&
            !_children.any(
              (c) => c['MaSinhVien'].toString() == _selectedMssv,
            )) {
          _selectedMssv = '';
        }
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Không thể kết nối máy chủ: $e';
      });
    }
  }

  Future<void> _acknowledgeAndReply(Map<String, dynamic> item) async {
    final bool isNotice = item['_kind'] == 'NOTICE';
    final int id =
        int.tryParse(
          (isNotice ? item['MaThongBao'] : item['MaCanhBao'])?.toString() ?? '',
        ) ??
        0;
    if (id == 0) return;

    final replyCtrl = TextEditingController(
      text: (item['PhanHoiPhuHuynh'] ?? '').toString(),
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          isNotice
              ? 'Xác nhận & phản hồi thông báo'
              : 'Xác nhận & phản hồi cảnh báo',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              (item['TieuDe'] ?? 'Thông báo học vụ').toString(),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: replyCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Lời nhắn phản hồi nhà trường (tùy chọn)',
                hintText: 'VD: Gia đình đã nắm thông tin và sẽ đôn đốc cháu học tập...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0056B3),
              foregroundColor: Colors.white,
            ),
            child: const Text('Xác nhận đã xem'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final endpoint = isNotice
          ? '$_baseUrl/api/phuhuynh/${Uri.encodeComponent(_maPhuHuynh)}/thong-bao/$id/xac-nhan'
          : '$_baseUrl/api/phuhuynh/${Uri.encodeComponent(_maPhuHuynh)}/canh-bao/$id/xac-nhan';

      final response = await http.post(
        Uri.parse(endpoint),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'PhanHoiPhuHuynh': replyCtrl.text.trim()}),
      );

      final data = jsonDecode(response.body);
      if (!mounted) return;

      if (response.statusCode == 200 && data['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              (data['message'] ?? 'Đã xác nhận với nhà trường.').toString(),
            ),
            backgroundColor: const Color(0xFF0F766E),
          ),
        );
        _fetchUnifiedFeed();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text((data['message'] ?? 'Xác nhận thất bại.').toString()),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Lỗi gửi xác nhận: $e')));
    }
  }

  List<dynamic> get _filteredItems {
    return _unifiedItems.where((item) {
      if (_selectedMssv.isNotEmpty &&
          item['MaSinhVien'].toString() != _selectedMssv) {
        return false;
      }
      if (_selectedSource != 'ALL' &&
          item['_sourceGroup'].toString() != _selectedSource) {
        return false;
      }
      return true;
    }).toList();
  }

  Color _levelColor(Map<String, dynamic> item) {
    if (item['_kind'] == 'NOTICE') {
      return const Color(0xFF0369A1);
    }
    final lv = (item['MucCanhBao'] ?? '').toString().toLowerCase();
    if (lv.contains('cấm thi') ||
        lv.contains('mức 3') ||
        lv.contains('buộc thôi học') ||
        lv.contains('khẩn')) {
      return const Color(0xFFDC2626);
    }
    if (lv.contains('mức 2') || lv.contains('cảnh báo')) {
      return const Color(0xFFD97706);
    }
    return const Color(0xFF1D4ED8);
  }

  String _formatDate(dynamic raw) {
    if (raw == null) return '';
    final str = raw.toString();
    final dt = DateTime.tryParse(str);
    if (dt == null) return str;
    final local = dt.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredItems;
    final unreadCount = items
        .where((w) => w['DaDoc'] != true && w['DaDoc'] != 1)
        .length;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0056B3),
        foregroundColor: Colors.white,
        title: const Text(
          'Thông báo & Cảnh báo học vụ',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        actions: [
          IconButton(
            onPressed: _fetchUnifiedFeed,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Làm mới',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 46,
                      color: Color(0xFFDC2626),
                    ),
                    const SizedBox(height: 10),
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      onPressed: _fetchUnifiedFeed,
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _fetchUnifiedFeed,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1E3A8A), Color(0xFF2563EB)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.notifications_active_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Hộp thư Giảng viên & Cố vấn học tập',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Tổng ${items.length} thông báo/cảnh báo • $unreadCount chưa xác nhận',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildSourceChip('ALL', 'Tất cả nguồn'),
                        const SizedBox(width: 8),
                        _buildSourceChip('LECTURER', 'Giảng viên gửi'),
                        const SizedBox(width: 8),
                        _buildSourceChip('ADVISOR', 'Cố vấn học tập gửi'),
                      ],
                    ),
                  ),
                  if (_children.length > 1) ...[
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            label: const Text('Tất cả con'),
                            selected: _selectedMssv.isEmpty,
                            onSelected: (_) =>
                                setState(() => _selectedMssv = ''),
                          ),
                          const SizedBox(width: 8),
                          ..._children.map((c) {
                            final mssv = c['MaSinhVien'].toString();
                            final name = (c['HoTenSinhVien'] ?? mssv)
                                .toString();
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text('$name ($mssv)'),
                                selected: _selectedMssv == mssv,
                                onSelected: (_) =>
                                    setState(() => _selectedMssv = mssv),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  if (items.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Column(
                        children: [
                          Icon(
                            Icons.verified_user_rounded,
                            size: 48,
                            color: Color(0xFF10B981),
                          ),
                          SizedBox(height: 10),
                          Text(
                            'Chưa có thông báo hoặc cảnh báo nào từ Giảng viên / Cố vấn học tập.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF334155),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...items.map((raw) {
                      final item = Map<String, dynamic>.from(raw as Map);
                      return _buildUnifiedCard(item);
                    }),
                ],
              ),
            ),
    );
  }

  Widget _buildSourceChip(String code, String label) {
    final selected = _selectedSource == code;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      selected: selected,
      onSelected: (_) => setState(() => _selectedSource = code),
    );
  }

  Widget _buildUnifiedCard(Map<String, dynamic> item) {
    final bool isNotice = item['_kind'] == 'NOTICE';
    final bool isAdvisor = item['_sourceGroup'] == 'ADVISOR';
    final color = _levelColor(item);
    final bool daDoc = item['DaDoc'] == true || item['DaDoc'] == 1;
    final String hoTenSv = (item['HoTenSinhVien'] ?? '').toString();
    final String mssv = (item['MaSinhVien'] ?? '').toString();
    final String tenMon = (item['TenMonHoc'] ?? '').toString();
    final String maMon = (item['MaMonHoc'] ?? '').toString();
    final String tenLopHp = (item['TenLopHocPhan'] ?? '').toString();
    final String nguoiGui = (item['TenNguoiGui'] ?? '').toString();
    final String senderBadge = (item['_senderBadge'] ?? '').toString();
    final String mucCanhBao = isNotice
        ? ((item['LoaiThongBao'] ?? 'Thông báo lớp học phần').toString())
        : ((item['MucCanhBao'] ?? 'Cảnh báo học vụ').toString());
    final String tieuDe = (item['TieuDe'] ?? 'Thông báo học vụ').toString();
    final String noiDung =
        (isNotice ? item['NoiDung'] : item['LyDo'])?.toString() ?? '';
    final String phanHoi = (item['PhanHoiPhuHuynh'] ?? '').toString();
    final int buoiVangKp =
        int.tryParse((item['SoBuoiVangKhongPhep'] ?? '0').toString()) ?? 0;
    final String lyDoVang = (item['LyDoVangGanNhat'] ?? '').toString();
    final bool hasFailedText =
        noiDung.toUpperCase().contains('RỚT MÔN') &&
        !noiDung.toUpperCase().contains('KHÔNG RỚT MÔN');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: daDoc ? const Color(0xFFE2E8F0) : color.withOpacity(0.45),
          width: daDoc ? 1 : 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isAdvisor
                      ? const Color(0xFFF3E8FF)
                      : const Color(0xFFE0F2FE),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  senderBadge,
                  style: TextStyle(
                    color: isAdvisor
                        ? const Color(0xFF7E22CE)
                        : const Color(0xFF0369A1),
                    fontWeight: FontWeight.w800,
                    fontSize: 11.5,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    mucCanhBao,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w800,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: daDoc
                      ? const Color(0xFFDCFCE7)
                      : const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  daDoc ? 'Đã xác nhận' : 'Mới',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: daDoc
                        ? const Color(0xFF15803D)
                        : const Color(0xFFB45309),
                  ),
                ),
              ),
            ],
          ),
          if (hasFailedText) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                '⚠️ Tình trạng học tập: Sinh viên có môn RỚT / NỢ MÔN',
                style: TextStyle(
                  color: Color(0xFFB91C1C),
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            tieuDe,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Sinh viên: $hoTenSv ($mssv)',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1E3A8A),
            ),
          ),
          if (tenMon.isNotEmpty || maMon.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              'Môn học: ${tenMon.isNotEmpty ? tenMon : maMon}${tenLopHp.isNotEmpty ? ' ($tenLopHp)' : ''}',
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
            ),
          ],
          if (buoiVangKp > 0) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Vắng không phép: $buoiVangKp buổi${lyDoVang.isNotEmpty ? ' • Lý do: $lyDoVang' : ''}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFB91C1C),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Text(
              noiDung,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF334155),
                height: 1.45,
              ),
            ),
          ),
          if (phanHoi.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFBBF7D0)),
              ),
              child: Text(
                'Phản hồi của gia đình: $phanHoi',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFF166534),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${nguoiGui.isNotEmpty ? 'Người gửi: $nguoiGui • ' : ''}${_formatDate(item['_sortTime'])}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _acknowledgeAndReply(item),
                icon: Icon(
                  daDoc ? Icons.edit_note_rounded : Icons.check_circle_outline,
                  size: 18,
                ),
                label: Text(daDoc ? 'Cập nhật phản hồi' : 'Xác nhận đã xem'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
