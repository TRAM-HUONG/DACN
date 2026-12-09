import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';

class PdtThongBaoPage extends StatefulWidget {
  const PdtThongBaoPage({super.key});

  @override
  State<PdtThongBaoPage> createState() => _PdtThongBaoPageState();
}

class _PdtThongBaoPageState extends State<PdtThongBaoPage> {
  static const Color _bgDarkEmerald = Color(0xFF14362B);
  static const Color _cardEmerald = Color(0xFF1D493B);
  static const Color _cardElevated = Color(0xFF255B4A);
  static const Color _borderEmerald = Color(0xFF397A64);
  static const Color _accentMint = Color(0xFF6EE7B7);
  static const Color _accentGold = Color(0xFFFCD34D);
  static const Color _dangerSoft = Color(0xFFFCA5A5);
  static const Color _dangerBg = Color(0xFF5A1C24);
  static const Color _dangerBorder = Color(0xFFF87171);
  static const Color _textLight = Color(0xFFECFDF5);
  static const Color _textMuted = Color(0xFFA7F3D0);

  static const String _apiBase = 'https://dacn-onwe.onrender.com/api';

  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  List _notices = [];
  List _classes = [];
  List _bannedStudents = [];

  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  final _searchBannedController = TextEditingController();

  String _loaiThongBao = 'ThoiKhoaBieu';
  String _doiTuongNhan = 'TatCa';
  String? _selectedClassCode;
  String _selectedBannedClassFilter = '';
  String _searchBannedQuery = '';

  Map<String, dynamic> _asMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v));
    }
    return {};
  }

  List _asMapList(dynamic raw) {
    if (raw is! Iterable) return [];
    return [
      for (final item in raw)
        if (item is Map) _asMap(item),
    ];
  }

  @override
  void initState() {
    super.initState();
    _searchBannedController.addListener(() {
      setState(() {
        _searchBannedQuery = _searchBannedController.text.trim().toLowerCase();
      });
    });
    _loadData();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    _searchBannedController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final noticesRes = await http
          .get(Uri.parse('$_apiBase/thong-bao/pdt'))
          .timeout(const Duration(seconds: 10));

      final noticesBody = _asMap(jsonDecode(noticesRes.body));
      if (noticesRes.statusCode != 200) {
        throw Exception(
          noticesBody['message']?.toString() ??
              'Không tải được danh sách thông báo.',
        );
      }

      List loadedClasses = [];
      for (final url in [
        '$_apiBase/thong-bao/lop-hanh-chinh',
        '$_apiBase/danh-muc/lop-hanh-chinh',
      ]) {
        try {
          final classRes = await http
              .get(Uri.parse(url))
              .timeout(const Duration(seconds: 6));
          if (classRes.statusCode == 200) {
            final classBody = _asMap(jsonDecode(classRes.body));
            final parsed = _asMapList(
              classBody['classes'] ?? classBody['data'] ?? classBody['items'],
            );
            if (parsed.isNotEmpty) {
              loadedClasses = parsed;
              break;
            }
          }
        } catch (_) {}
      }

      final parsedNotices = _asMapList(
        noticesBody['notices'] ?? noticesBody['data'] ?? noticesBody['items'],
      );

      List parsedBanned = _asMapList(noticesBody['bannedStudents']);
      if (parsedBanned.isEmpty) {
        final seenKeys = <String>{};
        for (final n in parsedNotices) {
          for (final item in _asMapList(n['danhSachCamThi'])) {
            final key =
                '${item['MaSinhVien'] ?? ''}|${item['MaLopHocPhan'] ?? item['MaMonHoc'] ?? ''}';
            if (seenKeys.add(key)) {
              parsedBanned.add(item);
            }
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _notices = parsedNotices;
        _classes = loadedClasses;
        _bannedStudents = parsedBanned;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Lỗi kết nối tới backend ($_apiBase): ${e.toString()}';
      });
    }
  }

  Map<String, String> _dbClassMap() {
    final map = <String, String>{};

    // 1. Lấy trực tiếp từ bảng LopHanhChinh qua API CSDL
    for (final item in _classes) {
      final code = (item['MaLopHanhChinh'] ?? '').toString().trim();
      if (code.isEmpty) continue;
      final name = (item['TenLopHanhChinh'] ?? '').toString().trim();
      map[code] = name.isNotEmpty ? '$code - $name' : code;
    }

    // 2. Bổ sung mã lớp nếu có trong danh sách cấm thi / thông báo mà chưa có trong _classes
    for (final s in _bannedStudents) {
      final code = (s['MaLopHanhChinh'] ?? '').toString().trim();
      if (code.isNotEmpty && !map.containsKey(code)) {
        map[code] = code;
      }
    }
    for (final n in _notices) {
      final code = (n['MaLopHanhChinh'] ?? '').toString().trim();
      if (code.isNotEmpty && !map.containsKey(code)) {
        map[code] = code;
      }
    }

    return map;
  }

  List _filteredBannedStudents() {
    return _bannedStudents.where((row) {
      final lop = (row['MaLopHanhChinh'] ?? '').toString().trim();
      if (_selectedBannedClassFilter.isNotEmpty &&
          lop != _selectedBannedClassFilter) {
        return false;
      }
      if (_searchBannedQuery.isNotEmpty) {
        final hay =
            '${row['MaSinhVien'] ?? ''} ${row['TenSinhVien'] ?? ''} ${row['MaMonHoc'] ?? ''} ${row['TenMonHoc'] ?? ''} $lop'
                .toLowerCase();
        if (!hay.contains(_searchBannedQuery)) return false;
      }
      return true;
    }).toList();
  }

  void _prepareBanNoticeForFilteredClass() {
    final filtered = _filteredBannedStudents();
    final classLabel = _selectedBannedClassFilter.isEmpty
        ? 'tất cả các lớp'
        : 'lớp $_selectedBannedClassFilter';
    final uniqueStudents = <String>{
      for (final r in filtered)
        if ((r['MaSinhVien'] ?? '').toString().trim().isNotEmpty)
          '${r['TenSinhVien'] ?? ''} (${r['MaSinhVien']}) - ${r['MaMonHoc'] ?? ''}',
    };

    setState(() {
      _loaiThongBao = 'DiemDanhCamThi';
      _doiTuongNhan = 'TatCa';
      _selectedClassCode = _selectedBannedClassFilter.isEmpty
          ? null
          : _selectedBannedClassFilter;
      _titleController.text =
          'Thông báo danh sách sinh viên bị cấm thi ($classLabel)';
      _contentController.text = uniqueStudents.isEmpty
          ? 'Nhà trường thông báo danh sách sinh viên vi phạm chuyên cần / bị cấm thi thuộc $classLabel. Đề nghị sinh viên và phụ huynh kiểm tra chi tiết.'
          : 'Nhà trường thông báo các trường hợp bị cấm thi thuộc $classLabel: ${uniqueStudents.join('; ')}.';
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Đã điền sẵn mẫu thông báo cấm thi ở cột bên trái. Kiểm tra và bấm "Đăng thông báo".',
        ),
      ),
    );
  }

  Future<void> _createNotice() async {
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();
    final senderCode = (AuthSession.instance.userCode ?? 'ND_PDT01').trim();

    if (title.isEmpty || content.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập đầy đủ Tiêu đề và Nội dung thông báo.'),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final payload = <String, dynamic>{
        'TieuDe': title,
        'NoiDung': content,
        'LoaiThongBao': _loaiThongBao,
        'DoiTuongNhan': _doiTuongNhan,
        'MaLopHanhChinh':
            (_selectedClassCode == null || _selectedClassCode!.isEmpty)
            ? null
            : _selectedClassCode,
        'MaNguoiDang': senderCode.isEmpty ? 'ND_PDT01' : senderCode,
      };

      final res = await http
          .post(
            Uri.parse('$_apiBase/thong-bao/pdt'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));

      final body = _asMap(jsonDecode(res.body));
      if (res.statusCode == 200 || res.statusCode == 201) {
        _titleController.clear();
        _contentController.clear();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              body['message']?.toString() ?? 'Đã đăng thông báo thành công.',
            ),
          ),
        );
        await _loadData();
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              body['message']?.toString() ?? 'Không thể tạo thông báo.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi gửi thông báo: ${e.toString()}')),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _deleteNotice(dynamic maThongBao) async {
    if (maThongBao == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardEmerald,
        title: const Text(
          'Xác nhận xóa thông báo',
          style: TextStyle(color: _textLight, fontSize: 16),
        ),
        content: const Text(
          'Bạn có chắc chắn muốn xóa thông báo này không?',
          style: TextStyle(color: _textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy', style: TextStyle(color: _textMuted)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: _dangerBorder,
              foregroundColor: Colors.white,
            ),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final res = await http
          .delete(Uri.parse('$_apiBase/thong-bao/pdt/$maThongBao'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200 && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Đã xóa thông báo.')));
        await _loadData();
      }
    } catch (_) {}
  }

  String _formatAudience(String raw) {
    switch (raw) {
      case 'SinhVien':
        return 'Sinh viên';
      case 'PhuHuynh':
        return 'Phụ huynh';
      case 'TatCa':
      default:
        return 'Sinh viên & Phụ huynh';
    }
  }

  String _formatNoticeType(String raw) {
    switch (raw) {
      case 'GiangVienCvht':
        return 'Giảng viên bộ môn & CVHT';
      case 'DiemDanhCamThi':
        return 'Điểm danh, nghỉ nhiều & cấm thi';
      case 'ThoiKhoaBieu':
      default:
        return 'Thời khóa biểu';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgDarkEmerald,
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E3B2C),
        foregroundColor: Colors.white,
        title: const Text(
          'Quản lý thông báo & Cấm thi theo lớp (PDT)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            onPressed: _loadData,
            tooltip: 'Tải lại',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: _accentMint))
          : _errorMessage != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _errorMessage!,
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
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isTwoColumns = constraints.maxWidth >= 820;

                  final leftColumn = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildCreateNoticeCard(),
                      const SizedBox(height: 16),
                      const Text(
                        'DANH SÁCH THÔNG BÁO ĐÃ ĐĂNG',
                        style: TextStyle(
                          color: _textLight,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_notices.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: _cardEmerald,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: _borderEmerald),
                          ),
                          child: const Center(
                            child: Text(
                              'Chưa có thông báo nào được đăng.',
                              style: TextStyle(color: _textMuted),
                            ),
                          ),
                        )
                      else
                        for (final n in _notices) _buildNoticeItemCard(n),
                    ],
                  );

                  final rightColumn = _buildBannedStudentsPanel();

                  if (isTwoColumns) {
                    return SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 6, child: leftColumn),
                          const SizedBox(width: 14),
                          Expanded(flex: 5, child: rightColumn),
                        ],
                      ),
                    );
                  }

                  return ListView(
                    padding: const EdgeInsets.all(14),
                    children: [
                      rightColumn,
                      const SizedBox(height: 16),
                      leftColumn,
                    ],
                  );
                },
              ),
            ),
    );
  }

  Widget _buildBannedStudentsPanel() {
    final dbClasses = _dbClassMap();
    final safeFilterValue = dbClasses.containsKey(_selectedBannedClassFilter)
        ? _selectedBannedClassFilter
        : '';
    final filtered = _filteredBannedStudents();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardEmerald,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderEmerald),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.block_rounded, color: _dangerSoft, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'SINH VIÊN BỊ CẤM THI THEO LỚP',
                  style: TextStyle(
                    color: _textLight,
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _dangerBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _dangerBorder),
                ),
                child: Text(
                  '${filtered.length} môn cấm thi',
                  style: const TextStyle(
                    color: _dangerSoft,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: safeFilterValue,
            isExpanded: true,
            dropdownColor: _cardElevated,
            style: const TextStyle(
              color: _textLight,
              fontWeight: FontWeight.w600,
            ),
            decoration: _inputDecoration('Lọc theo lớp hành chính (CSDL)'),
            items: [
              const DropdownMenuItem<String>(
                value: '',
                child: Text('Tất cả các lớp'),
              ),
              for (final entry in dbClasses.entries)
                DropdownMenuItem<String>(
                  value: entry.key,
                  child: Text(entry.value, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (val) =>
                setState(() => _selectedBannedClassFilter = (val ?? '').trim()),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _searchBannedController,
            style: const TextStyle(color: _textLight),
            decoration: _inputDecoration('Tìm MSSV, họ tên hoặc môn học'),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _prepareBanNoticeForFilteredClass,
              style: OutlinedButton.styleFrom(
                foregroundColor: _accentGold,
                side: const BorderSide(color: _accentGold),
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
              icon: const Icon(Icons.campaign_rounded, size: 18),
              label: const Text(
                'Đưa danh sách lớp này vào form thông báo',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _cardElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _borderEmerald),
              ),
              child: const Text(
                'Không có sinh viên nào bị cấm thi theo bộ lọc hiện tại.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _textMuted, fontSize: 12.5),
              ),
            )
          else
            for (final s in filtered)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: _cardElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _dangerBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${s['TenSinhVien'] ?? '-'} (${s['MaSinhVien'] ?? '-'})',
                            style: const TextStyle(
                              color: _textLight,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _dangerBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'CẤM THI',
                            style: TextStyle(
                              color: _dangerSoft,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Lớp: ${s['MaLopHanhChinh'] ?? '-'} • HK: ${s['MaHocKy'] ?? '-'}',
                      style: const TextStyle(color: _accentGold, fontSize: 12),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Môn: ${s['MaMonHoc'] ?? ''} - ${s['TenMonHoc'] ?? ''}',
                      style: const TextStyle(color: _textLight, fontSize: 12.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Vắng KP: ${s['SoBuoiVangKhongPhep'] ?? 0} • Vắng CP: ${s['SoBuoiVangCoPhep'] ?? 0} • Tổng nghỉ: ${s['TongBuoiNghi'] ?? 0}/${s['TongSoBuoi'] ?? 0} buổi',
                      style: const TextStyle(color: _textMuted, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildClassDropdown() {
    final dbClasses = _dbClassMap();
    final currentVal =
        (_selectedClassCode != null &&
            dbClasses.containsKey(_selectedClassCode))
        ? _selectedClassCode!
        : '';

    return DropdownButtonFormField<String>(
      value: currentVal,
      isExpanded: true,
      dropdownColor: _cardElevated,
      style: const TextStyle(color: _textLight, fontWeight: FontWeight.w600),
      decoration: _inputDecoration('Chọn lớp hành chính (CSDL)'),
      items: [
        const DropdownMenuItem<String>(
          value: '',
          child: Text('Tất cả các lớp (Toàn trường)'),
        ),
        for (final entry in dbClasses.entries)
          DropdownMenuItem<String>(
            value: entry.key,
            child: Text(entry.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (val) => setState(
        () => _selectedClassCode = (val == null || val.isEmpty) ? null : val,
      ),
    );
  }

  Widget _buildCreateNoticeCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardEmerald,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderEmerald),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.campaign_rounded, color: _accentMint, size: 20),
              SizedBox(width: 8),
              Text(
                'SOẠN THÔNG BÁO MỚI',
                style: TextStyle(
                  color: _textLight,
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _titleController,
            style: const TextStyle(color: _textLight),
            decoration: _inputDecoration('Tiêu đề thông báo'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _contentController,
            maxLines: 3,
            style: const TextStyle(color: _textLight),
            decoration: _inputDecoration('Nội dung thông báo'),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, box) {
              final isWide = box.maxWidth >= 560;
              final typeField = DropdownButtonFormField<String>(
                value: _loaiThongBao,
                isExpanded: true,
                dropdownColor: _cardElevated,
                style: const TextStyle(
                  color: _textLight,
                  fontWeight: FontWeight.w600,
                ),
                decoration: _inputDecoration('Loại thông báo'),
                items: const [
                  DropdownMenuItem(
                    value: 'ThoiKhoaBieu',
                    child: Text('Thời khóa biểu (SV & Phụ huynh)'),
                  ),
                  DropdownMenuItem(
                    value: 'GiangVienCvht',
                    child: Text('Giảng viên bộ môn & CVHT'),
                  ),
                  DropdownMenuItem(
                    value: 'DiemDanhCamThi',
                    child: Text('Điểm danh, nghỉ nhiều & cấm thi'),
                  ),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _loaiThongBao = val);
                },
              );

              final audienceField = DropdownButtonFormField<String>(
                value: _doiTuongNhan,
                isExpanded: true,
                dropdownColor: _cardElevated,
                style: const TextStyle(
                  color: _textLight,
                  fontWeight: FontWeight.w600,
                ),
                decoration: _inputDecoration('Đối tượng nhận'),
                items: const [
                  DropdownMenuItem(
                    value: 'TatCa',
                    child: Text('Sinh viên & Phụ huynh'),
                  ),
                  DropdownMenuItem(value: 'SinhVien', child: Text('Sinh viên')),
                  DropdownMenuItem(value: 'PhuHuynh', child: Text('Phụ huynh')),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _doiTuongNhan = val);
                },
              );

              if (isWide) {
                return Row(
                  children: [
                    Expanded(child: typeField),
                    const SizedBox(width: 10),
                    Expanded(child: audienceField),
                  ],
                );
              }
              return Column(
                children: [
                  typeField,
                  const SizedBox(height: 10),
                  audienceField,
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          _buildClassDropdown(),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: _isSubmitting ? null : _createNotice,
              style: FilledButton.styleFrom(
                backgroundColor: _accentMint,
                foregroundColor: _bgDarkEmerald,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _bgDarkEmerald,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 18),
              label: Text(
                _isSubmitting ? 'Đang gửi...' : 'Đăng thông báo',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoticeItemCard(Map<String, dynamic> n) {
    final replies = _asMapList(n['phanHoi'] ?? n['responses']);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardEmerald,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderEmerald),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  '${n['TieuDe'] ?? ''}',
                  style: const TextStyle(
                    color: _accentMint,
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => _deleteNotice(n['MaThongBao']),
                tooltip: 'Xóa thông báo',
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: _dangerSoft,
                  size: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${n['NoiDung'] ?? ''}',
            style: const TextStyle(color: _textLight, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _BadgeChip(
                label:
                    'Loại: ${_formatNoticeType((n['LoaiThongBao'] ?? '').toString())}',
                color: _accentGold,
              ),
              _BadgeChip(
                label:
                    'Đối tượng: ${_formatAudience((n['DoiTuongNhan'] ?? 'TatCa').toString())}',
                color: _accentMint,
              ),
              _BadgeChip(
                label: 'Lớp: ${n['MaLopHanhChinh'] ?? 'Tất cả'}',
                color: _textMuted,
              ),
            ],
          ),
          if (n['NgayDang'] != null) ...[
            const SizedBox(height: 6),
            Text(
              'Ngày đăng: ${n['NgayDang']}',
              style: const TextStyle(color: _textMuted, fontSize: 11.5),
            ),
          ],
          if (replies.isNotEmpty) ...[
            const Divider(color: _borderEmerald, height: 16),
            Text(
              'Phản hồi đã ghi nhận (${replies.length}):',
              style: const TextStyle(
                color: _accentGold,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 6),
            for (final r in replies)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• ${r['MaNguoiNhan'] ?? ''} (${r['VaiTroNguoiGui'] ?? ''}): ${r['NoiDungPhanHoi'] ?? 'Đã đọc'}',
                  style: const TextStyle(color: _textLight, fontSize: 12),
                ),
              ),
          ],
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: _textMuted, fontSize: 13),
      filled: true,
      fillColor: _cardElevated,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _borderEmerald),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _borderEmerald),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _accentMint),
      ),
    );
  }
}

class _BadgeChip extends StatelessWidget {
  final String label;
  final Color color;

  const _BadgeChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: _PdtThongBaoPageState._cardElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _PdtThongBaoPageState._borderEmerald),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
