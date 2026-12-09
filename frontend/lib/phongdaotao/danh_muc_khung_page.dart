import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';
import '../layout/layout.dart';

class DanhMucKhungPage extends StatefulWidget {
  const DanhMucKhungPage({super.key});

  @override
  State<DanhMucKhungPage> createState() => _DanhMucKhungPageState();
}

class _DanhMucKhungPageState extends State<DanhMucKhungPage> {
  static String get _baseUrl {
    final host = Uri.base.host;
    if (host.isEmpty ||
        host == 'localhost' ||
        host == '127.0.0.1' ||
        host.startsWith('192.168.')) {
      return 'https://dacn-onwe.onrender.com/api/danh-muc-khung';
    }
    return 'http://$host:8080/api/danh-muc-khung';
  }

  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;
  String? _errorMessage;

  String _selectedNganh = '';
  String _selectedKhoa = '';
  int _selectedHocKyDuKien = 0; // 0: Tất cả kỳ | 1..8: HK 1..8
  int _activeTab = 0; // 0: Khung chương trình theo ngành | 1: Khoa & Ngành

  List _departments = [];
  List _majors = [];
  List _subjects = [];
  List _curriculum = [];

  @override
  void initState() {
    super.initState();
    _loadOverview();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Map<String, String> _headers() {
    final token = AuthSession.instance.token;
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  List _toMapList(dynamic raw) {
    final out = [];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          out.add(Map<String, dynamic>.from(item));
        }
      }
    }
    return out;
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError
            ? const Color(0xFF9B1C1C)
            : const Color(0xFF1F7A5C),
      ),
    );
  }

  Future<void> _loadOverview() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final params = <String, String>{};
      if (_selectedNganh.isNotEmpty) params['maNganh'] = _selectedNganh;
      if (_selectedKhoa.isNotEmpty) params['maKhoa'] = _selectedKhoa;
      if (_searchController.text.trim().isNotEmpty) {
        params['search'] = _searchController.text.trim();
      }

      final uri = Uri.parse('$_baseUrl/overview')
          .replace(queryParameters: params.isEmpty ? null : params);

      final res = await http
          .get(uri, headers: _headers())
          .timeout(const Duration(seconds: 10));
      final body = jsonDecode(res.body);

      if (res.statusCode == 200 && body is Map && body['data'] is Map) {
        final data = body['data'] as Map;
        setState(() {
          _departments = _toMapList(data['departments']);
          _majors = _toMapList(data['majors']);
          _subjects = _toMapList(data['subjects']);
          _curriculum = _toMapList(data['curriculum']);
          final nextMajor = data['selectedNganh']?.toString() ?? '';
          if (nextMajor.isNotEmpty) {
            _selectedNganh = nextMajor;
          } else if (_majors.isEmpty) {
            _selectedNganh = '';
          }
        });
      } else {
        setState(() {
          _errorMessage = body is Map && body['message'] != null
              ? body['message'].toString()
              : 'Không thể tải dữ liệu danh mục và khung chương trình.';
        });
      }
    } catch (_) {
      setState(() {
        _errorMessage =
            'Không thể kết nối máy chủ backend ($_baseUrl). Hãy kiểm tra Node.js và SQL Server.';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _openAddToCurriculumDialog({
    Map<String, dynamic>? existingItem,
  }) async {
    if (_selectedNganh.isEmpty && _majors.isEmpty) {
      _showSnack('Chưa có ngành học nào.', isError: true);
      return;
    }

    var targetNganh =
        existingItem?['MaNganh']?.toString() ??
        (_selectedNganh.isNotEmpty
            ? _selectedNganh
            : (_majors.first['MaNganh']?.toString() ?? ''));
    var createNewSubject = existingItem == null && _subjects.isEmpty;
    var selectedSubject =
        existingItem?['MaMonHoc']?.toString() ??
        (_subjects.isNotEmpty
            ? (_subjects.first['MaMonHoc']?.toString() ?? '')
            : '');
    final defaultHk = _selectedHocKyDuKien > 0 ? _selectedHocKyDuKien : 1;
    var hocKyDuKien =
        int.tryParse(existingItem?['HocKyDuKien']?.toString() ?? '') ??
        defaultHk;
    var batBuoc = existingItem == null
        ? true
        : (existingItem['BatBuoc'] == true ||
              existingItem['BatBuoc'] == 1 ||
              existingItem['BatBuoc']?.toString() == 'true');

    final maMonCtrl = TextEditingController();
    final tenMonCtrl = TextEditingController();
    final tinChiCtrl = TextEditingController(text: '3');
    final ltCtrl = TextEditingController(text: '30');
    final thCtrl = TextEditingController(text: '15');
    final gkCtrl = TextEditingController(text: '30');
    final ckCtrl = TextEditingController(text: '70');
    var selectedKhoaMon = _departments.isNotEmpty
        ? (_departments.first['MaKhoa']?.toString() ?? '')
        : '';
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFFFCFDFC),
              title: Text(
                existingItem != null
                    ? 'Đổi học kỳ dự kiến'
                    : 'Thêm học phần vào khung ngành',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F382A),
                ),
              ),
              content: SizedBox(
                width: 460,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        value: _majors.any((m) => m['MaNganh'] == targetNganh)
                            ? targetNganh
                            : (_majors.isNotEmpty
                                  ? _majors.first['MaNganh'].toString()
                                  : null),
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Ngành học *',
                        ),
                        items: [
                          for (final m in _majors)
                            DropdownMenuItem<String>(
                              value: m['MaNganh'].toString(),
                              child: Text(
                                '${m['MaNganh']} — ${m['TenNganh']}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: existingItem != null
                            ? null
                            : (v) {
                                if (v != null) {
                                  setDialogState(() => targetNganh = v);
                                }
                              },
                      ),
                      if (existingItem == null) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: ChoiceChip(
                                label: const Text('Chọn môn có sẵn'),
                                selected: !createNewSubject,
                                onSelected: (_) => setDialogState(
                                  () => createNewSubject = false,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ChoiceChip(
                                label: const Text('Tạo môn mới'),
                                selected: createNewSubject,
                                onSelected: (_) => setDialogState(
                                  () => createNewSubject = true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (!createNewSubject)
                          DropdownButtonFormField<String>(
                            value:
                                _subjects.any(
                                  (s) => s['MaMonHoc'] == selectedSubject,
                                )
                                ? selectedSubject
                                : (_subjects.isNotEmpty
                                      ? _subjects.first['MaMonHoc'].toString()
                                      : null),
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Học phần *',
                            ),
                            items: [
                              for (final s in _subjects)
                                DropdownMenuItem<String>(
                                  value: s['MaMonHoc'].toString(),
                                  child: Text(
                                    '${s['MaMonHoc']} — ${s['TenMonHoc']} (${s['SoTinChi']} TC)',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                setDialogState(() => selectedSubject = v);
                              }
                            },
                          )
                        else ...[
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: maMonCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Mã môn *',
                                    hintText: 'VD: SE301',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  controller: tinChiCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Số tín chỉ *',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: tenMonCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Tên học phần *',
                            ),
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            value:
                                _departments.any(
                                  (d) => d['MaKhoa'] == selectedKhoaMon,
                                )
                                ? selectedKhoaMon
                                : (_departments.isNotEmpty
                                      ? _departments.first['MaKhoa'].toString()
                                      : null),
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Khoa *',
                            ),
                            items: [
                              for (final d in _departments)
                                DropdownMenuItem<String>(
                                  value: d['MaKhoa'].toString(),
                                  child: Text(
                                    '${d['MaKhoa']} — ${d['TenKhoa']}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                setDialogState(() => selectedKhoaMon = v);
                              }
                            },
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: ltCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Tiết LT',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  controller: thCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Tiết TH',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  controller: gkCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'GK %',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  controller: ckCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'CK %',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              value: hocKyDuKien,
                              decoration: const InputDecoration(
                                labelText: 'Học kỳ dự kiến',
                              ),
                              items: [
                                for (var hk = 1; hk <= 8; hk++)
                                  DropdownMenuItem<int>(
                                    value: hk,
                                    child: Text('Học kỳ $hk'),
                                  ),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setDialogState(() => hocKyDuKien = v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<bool>(
                              value: batBuoc,
                              decoration: const InputDecoration(
                                labelText: 'Tính chất',
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: true,
                                  child: Text('Bắt buộc'),
                                ),
                                DropdownMenuItem(
                                  value: false,
                                  child: Text('Tự chọn'),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setDialogState(() => batBuoc = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(ctx),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          setDialogState(() => saving = true);
                          try {
                            var monCode = selectedSubject;

                            if (existingItem == null && createNewSubject) {
                              monCode = maMonCtrl.text.trim();
                              final gk = int.tryParse(gkCtrl.text.trim()) ?? 30;
                              final ck = int.tryParse(ckCtrl.text.trim()) ?? 70;
                              if (monCode.isEmpty ||
                                  tenMonCtrl.text.trim().isEmpty) {
                                _showSnack(
                                  'Nhập đủ mã và tên học phần.',
                                  isError: true,
                                );
                                return;
                              }
                              if (gk + ck != 100) {
                                _showSnack(
                                  'Tổng GK + CK phải bằng 100%.',
                                  isError: true,
                                );
                                return;
                              }

                              final subRes = await http.post(
                                Uri.parse('$_baseUrl/mon-hoc'),
                                headers: _headers(),
                                body: jsonEncode({
                                  'maMonHoc': monCode,
                                  'tenMonHoc': tenMonCtrl.text.trim(),
                                  'maKhoa': selectedKhoaMon,
                                  'soTinChi':
                                      int.tryParse(tinChiCtrl.text.trim()) ?? 3,
                                  'soTietLyThuyet':
                                      int.tryParse(ltCtrl.text.trim()) ?? 30,
                                  'soTietThucHanh':
                                      int.tryParse(thCtrl.text.trim()) ?? 15,
                                  'tyLeGiuaKy': gk,
                                  'tyLeCuoiKy': ck,
                                }),
                              );
                              final subBody = jsonDecode(subRes.body);
                              if (subRes.statusCode != 200 &&
                                  subRes.statusCode != 201) {
                                _showSnack(
                                  subBody is Map && subBody['message'] != null
                                      ? subBody['message'].toString()
                                      : 'Không thể tạo học phần mới.',
                                  isError: true,
                                );
                                return;
                              }
                            }

                            final ctkRes = await http.post(
                              Uri.parse('$_baseUrl/khung-chuong-trinh'),
                              headers: _headers(),
                              body: jsonEncode({
                                'maNganh': targetNganh,
                                'maMonHoc': monCode,
                                'hocKyDuKien': hocKyDuKien,
                                'batBuoc': batBuoc,
                              }),
                            );
                            final ctkBody = jsonDecode(ctkRes.body);
                            if (ctkRes.statusCode == 200 ||
                                ctkRes.statusCode == 201) {
                              if (ctx.mounted) Navigator.pop(ctx);
                              _selectedNganh = targetNganh;
                              _showSnack(
                                ctkBody is Map && ctkBody['message'] != null
                                    ? ctkBody['message'].toString()
                                    : 'Đã lưu vào khung chương trình.',
                              );
                              await _loadOverview();
                            } else {
                              _showSnack(
                                ctkBody is Map && ctkBody['message'] != null
                                    ? ctkBody['message'].toString()
                                    : 'Không thể lưu khung chương trình.',
                                isError: true,
                              );
                            }
                          } catch (_) {
                            _showSnack(
                              'Lỗi kết nối khi lưu dữ liệu.',
                              isError: true,
                            );
                          } finally {
                            if (ctx.mounted) {
                              setDialogState(() => saving = false);
                            }
                          }
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1F7A5C),
                  ),
                  child: const Text('Lưu'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _deleteCurriculumItem(int id) async {
    try {
      final res = await http.delete(
        Uri.parse('$_baseUrl/khung-chuong-trinh/$id'),
        headers: _headers(),
      );
      final body = jsonDecode(res.body);
      if (res.statusCode == 200) {
        _showSnack('Đã gỡ môn khỏi khung chương trình.');
        await _loadOverview();
      } else {
        _showSnack(
          body is Map && body['message'] != null
              ? body['message'].toString()
              : 'Không thể xóa môn khỏi khung.',
          isError: true,
        );
      }
    } catch (_) {
      _showSnack('Lỗi kết nối khi xóa môn khỏi khung.', isError: true);
    }
  }

  Future<void> _deleteDepartment(Map<String, dynamic> dept) async {
    final maKhoa = (dept['MaKhoa'] ?? dept['maKhoa'] ?? '').toString().trim();
    final tenKhoa = (dept['TenKhoa'] ?? dept['tenKhoa'] ?? maKhoa)
        .toString()
        .trim();
    if (maKhoa.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận xóa khoa'),
        content: Text('Bạn có chắc muốn xóa khoa "$tenKhoa" ($maKhoa) không?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF9B1C1C),
            ),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final res = await http.delete(
        Uri.parse('$_baseUrl/khoa/$maKhoa'),
        headers: _headers(),
      );
      final body = jsonDecode(res.body);
      final isOk =
          res.statusCode == 200 && (body is! Map || body['success'] != false);
      final msg = body is Map && body['message'] != null
          ? body['message'].toString()
          : (isOk ? 'Đã xóa khoa.' : 'Không thể xóa khoa.');

      _showSnack(msg, isError: !isOk);
      if (isOk) {
        if (_selectedKhoa == maKhoa) {
          _selectedKhoa = '';
        }
        await _loadOverview();
      }
    } catch (_) {
      _showSnack('Lỗi kết nối khi xóa khoa.', isError: true);
    }
  }

  Future<void> _deleteMajor(String maNganh) async {
    final code = maNganh.trim();
    if (code.isEmpty) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa ngành học'),
        content: Text('Bạn có chắc muốn xóa ngành $code không?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF9B1C1C),
            ),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final res = await http.delete(
        Uri.parse('$_baseUrl/nganh-hoc/$code'),
        headers: _headers(),
      );
      final body = jsonDecode(res.body);
      if (res.statusCode == 200) {
        if (_selectedNganh == code) {
          _selectedNganh = '';
        }
        _showSnack(
          body is Map && body['message'] != null
              ? body['message'].toString()
              : 'Đã xóa ngành học.',
        );
        await _loadOverview();
      } else {
        _showSnack(
          body is Map && body['message'] != null
              ? body['message'].toString()
              : 'Không thể xóa ngành học.',
          isError: true,
        );
      }
    } catch (_) {
      _showSnack('Lỗi kết nối khi xóa ngành học.', isError: true);
    }
  }

  Future<void> _openMajorDialog({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final codeCtrl = TextEditingController(
      text: existing?['MaNganh']?.toString() ?? '',
    );
    final nameCtrl = TextEditingController(
      text: existing?['TenNganh']?.toString() ?? '',
    );
    final tcCtrl = TextEditingController(
      text: existing?['TongTinChiYeuCau']?.toString() ?? '125',
    );
    var khoaVal =
        existing?['MaKhoa']?.toString() ??
        (_selectedKhoa.isNotEmpty
            ? _selectedKhoa
            : (_departments.isNotEmpty
                  ? _departments.first['MaKhoa'].toString()
                  : ''));
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFFFCFDFC),
          title: Text(isEdit ? 'Sửa ngành học' : 'Thêm ngành học'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: codeCtrl,
                  enabled: !isEdit,
                  decoration: const InputDecoration(
                    labelText: 'Mã ngành *',
                    hintText: 'VD: CNTT',
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên ngành *',
                    hintText: 'VD: Công nghệ thông tin',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: _departments.any((d) => d['MaKhoa'] == khoaVal)
                      ? khoaVal
                      : (_departments.isNotEmpty
                            ? _departments.first['MaKhoa'].toString()
                            : null),
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Khoa *'),
                  items: [
                    for (final d in _departments)
                      DropdownMenuItem<String>(
                        value: d['MaKhoa'].toString(),
                        child: Text(
                          '${d['MaKhoa']} — ${d['TenKhoa']}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => khoaVal = v);
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: tcCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Tổng tín chỉ yêu cầu *',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final maNganh = codeCtrl.text.trim();
                      final tenNganh = nameCtrl.text.trim();
                      final tongTinChi = int.tryParse(tcCtrl.text.trim()) ?? 0;

                      if (maNganh.isEmpty ||
                          tenNganh.isEmpty ||
                          khoaVal.isEmpty) {
                        _showSnack(
                          'Vui lòng nhập đủ Mã ngành, Tên ngành và Khoa.',
                          isError: true,
                        );
                        return;
                      }
                      if (tongTinChi <= 0) {
                        _showSnack(
                          'Tổng tín chỉ yêu cầu phải lớn hơn 0.',
                          isError: true,
                        );
                        return;
                      }

                      setDialogState(() => saving = true);
                      try {
                        final res = await http.post(
                          Uri.parse('$_baseUrl/nganh-hoc'),
                          headers: _headers(),
                          body: jsonEncode({
                            'maNganh': maNganh,
                            'tenNganh': tenNganh,
                            'maKhoa': khoaVal,
                            'tongTinChiYeuCau': tongTinChi,
                          }),
                        );
                        final body = jsonDecode(res.body);
                        if (res.statusCode == 200 || res.statusCode == 201) {
                          if (ctx.mounted) Navigator.pop(ctx);
                          _selectedNganh = maNganh;
                          _showSnack(
                            body is Map && body['message'] != null
                                ? body['message'].toString()
                                : 'Đã lưu ngành học.',
                          );
                          await _loadOverview();
                        } else {
                          _showSnack(
                            body is Map && body['message'] != null
                                ? body['message'].toString()
                                : 'Không thể lưu ngành học.',
                            isError: true,
                          );
                        }
                      } catch (_) {
                        _showSnack(
                          'Lỗi kết nối khi lưu ngành học.',
                          isError: true,
                        );
                      } finally {
                        if (ctx.mounted) setDialogState(() => saving = false);
                      }
                    },
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1F7A5C),
              ),
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openDepartmentDialog({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final codeCtrl = TextEditingController(
      text: existing?['MaKhoa']?.toString() ?? '',
    );
    final nameCtrl = TextEditingController(
      text: existing?['TenKhoa']?.toString() ?? '',
    );
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFFFCFDFC),
          title: Text(isEdit ? 'Sửa khoa' : 'Thêm khoa'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: codeCtrl,
                  enabled: !isEdit,
                  decoration: const InputDecoration(labelText: 'Mã khoa *'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Tên khoa *'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setDialogState(() => saving = true);
                      try {
                        final res = await http.post(
                          Uri.parse('$_baseUrl/khoa'),
                          headers: _headers(),
                          body: jsonEncode({
                            'maKhoa': codeCtrl.text.trim(),
                            'tenKhoa': nameCtrl.text.trim(),
                          }),
                        );
                        if (res.statusCode == 200 || res.statusCode == 201) {
                          if (ctx.mounted) Navigator.pop(ctx);
                          _showSnack('Đã lưu khoa.');
                          await _loadOverview();
                        } else {
                          _showSnack('Không thể lưu khoa.', isError: true);
                        }
                      } finally {
                        if (ctx.mounted) setDialogState(() => saving = false);
                      }
                    },
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1F7A5C),
              ),
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTwoColumnCurriculum(bool isWide) {
    final selectedMajorObj = _majors.firstWhere(
      (m) => m['MaNganh']?.toString() == _selectedNganh,
      orElse: () => <String, dynamic>{},
    );

    final visibleCurriculum = _selectedHocKyDuKien == 0
        ? _curriculum
        : _curriculum
              .where(
                (item) =>
                    (int.tryParse(item['HocKyDuKien']?.toString() ?? '0') ??
                        0) ==
                    _selectedHocKyDuKien,
              )
              .toList();

    final leftCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Ngành học (${_majors.length})',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _openMajorDialog(),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('Ngành'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final m in _majors) ...[
              Builder(
                builder: (context) {
                  final code = m['MaNganh']?.toString() ?? '';
                  final active = code == _selectedNganh;
                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      setState(() => _selectedNganh = code);
                      _loadOverview();
                    },
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: active
                            ? const Color(0xFFE7F5EE)
                            : const Color(0xFFFCFDFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: active
                              ? const Color(0xFF1F7A5C)
                              : const Color(0xFFD8E6DF),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$code — ${m['TenNganh']}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'TC đã xếp: ${m['TongTinChiDaXep'] ?? 0}/${m['TongTinChiYeuCau'] ?? 125} • ${m['SoHocPhanDaXep'] ?? 0} môn',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF4B5E57),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Xóa ngành',
                            onPressed: () => _deleteMajor(code),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: Color(0xFF9B1C1C),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );

    final rightCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              runAlignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Text(
                  'Khung chương trình — $_selectedNganh (${visibleCurriculum.length} môn)',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 145,
                      child: DropdownButtonFormField<int>(
                        value: _selectedHocKyDuKien,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Học kỳ',
                          isDense: true,
                        ),
                        items: [
                          const DropdownMenuItem<int>(
                            value: 0,
                            child: Text('Tất cả kỳ'),
                          ),
                          for (var hk = 1; hk <= 8; hk++)
                            DropdownMenuItem<int>(
                              value: hk,
                              child: Text('Học kỳ $hk'),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            setState(() => _selectedHocKyDuKien = v);
                          }
                        },
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () => _openAddToCurriculumDialog(),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF1F7A5C),
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Thêm học phần'),
                    ),
                  ],
                ),
              ],
            ),
            if (selectedMajorObj.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                '${selectedMajorObj['TenNganh']} • Yêu cầu: ${selectedMajorObj['TongTinChiYeuCau']} TC',
                style: const TextStyle(fontSize: 12, color: Color(0xFF4B5E57)),
              ),
            ],
            const SizedBox(height: 10),
            if (visibleCurriculum.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('Chưa có học phần nào cho lựa chọn hiện tại.'),
              )
            else
              for (final item in visibleCurriculum) ...[
                Builder(
                  builder: (context) {
                    final id =
                        int.tryParse(
                          item['MaChuongTrinhKhung']?.toString() ?? '0',
                        ) ??
                        0;
                    final isReq =
                        item['BatBuoc'] == true ||
                        item['BatBuoc'] == 1 ||
                        item['BatBuoc']?.toString() == 'true';

                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F9F5),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFC6E3D5)),
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        runAlignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'HK ${item['HocKyDuKien']} • ${item['MaMonHoc']} — ${item['TenMonHoc']}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${item['SoTinChi']} TC (${item['SoTietLyThuyet']} LT / ${item['SoTietThucHanh']} TH) • ${isReq ? 'Bắt buộc' : 'Tự chọn'}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 6,
                            children: [
                              OutlinedButton(
                                onPressed: () => _openAddToCurriculumDialog(
                                  existingItem: item,
                                ),
                                child: const Text('Đổi kỳ'),
                              ),
                              OutlinedButton(
                                onPressed: () => _deleteCurriculumItem(id),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF9B1C1C),
                                ),
                                child: const Text('Gỡ'),
                              ),
                            ],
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
    );

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 4, child: leftCard),
          const SizedBox(width: 12),
          Expanded(flex: 8, child: rightCard),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [leftCard, const SizedBox(height: 12), rightCard],
    );
  }

  Widget _buildTwoColumnDeptAndMajor(bool isWide) {
    final deptCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Khoa (${_departments.length})',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _openDepartmentDialog(),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1F7A5C),
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('Thêm khoa'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final d in _departments)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFCFDFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFD8E6DF)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${d['MaKhoa']} — ${d['TenKhoa']}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            '${d['SoNganh'] ?? 0} ngành • ${d['SoMonHoc'] ?? 0} môn học',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Sửa khoa',
                      onPressed: () => _openDepartmentDialog(existing: d),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                    ),
                    IconButton(
                      tooltip: 'Xóa khoa',
                      onPressed: () => _deleteDepartment(d),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: Color(0xFF9B1C1C),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );

    final majorCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Ngành đào tạo (${_majors.length})',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _openMajorDialog(),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1F7A5C),
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('Thêm ngành'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final m in _majors)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF2F9F5),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFC6E3D5)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${m['MaNganh']} — ${m['TenNganh']}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            'Khoa: ${m['MaKhoa']} • Yêu cầu: ${m['TongTinChiYeuCau']} TC',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => _openMajorDialog(existing: m),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                    ),
                    IconButton(
                      onPressed: () =>
                          _deleteMajor(m['MaNganh']?.toString() ?? ''),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: Color(0xFF9B1C1C),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: deptCard),
          const SizedBox(width: 12),
          Expanded(child: majorCard),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [deptCard, const SizedBox(height: 12), majorCard],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 860;

    final children = <Widget>[
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: isWide ? 220 : double.infinity,
                child: DropdownButtonFormField<String>(
                  value: _departments.any((d) => d['MaKhoa'] == _selectedKhoa)
                      ? _selectedKhoa
                      : '',
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Khoa',
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('Tất cả khoa'),
                    ),
                    for (final d in _departments)
                      DropdownMenuItem<String>(
                        value: d['MaKhoa'].toString(),
                        child: Text(
                          '${d['MaKhoa']} — ${d['TenKhoa']}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    setState(() => _selectedKhoa = v ?? '');
                    _loadOverview();
                  },
                ),
              ),
              SizedBox(
                width: isWide ? 240 : double.infinity,
                child: DropdownButtonFormField<String>(
                  value: _majors.any((m) => m['MaNganh'] == _selectedNganh)
                      ? _selectedNganh
                      : (_majors.isNotEmpty
                            ? _majors.first['MaNganh'].toString()
                            : null),
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Ngành học',
                    isDense: true,
                  ),
                  items: [
                    for (final m in _majors)
                      DropdownMenuItem<String>(
                        value: m['MaNganh'].toString(),
                        child: Text(
                          '${m['MaNganh']} — ${m['TenNganh']}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => _selectedNganh = v);
                      _loadOverview();
                    }
                  },
                ),
              ),
              SizedBox(
                width: isWide ? 220 : double.infinity,
                child: TextField(
                  controller: _searchController,
                  onSubmitted: (_) => _loadOverview(),
                  decoration: const InputDecoration(
                    hintText: 'Tìm mã / tên môn...',
                    prefixIcon: Icon(Icons.search_rounded),
                    isDense: true,
                  ),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: _loadOverview,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Lọc'),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _activeTab == 0
                        ? FilledButton(
                            onPressed: () => setState(() => _activeTab = 0),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF1F7A5C),
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Khung chương trình'),
                          )
                        : OutlinedButton(
                            onPressed: () => setState(() => _activeTab = 0),
                            child: const Text('Khung chương trình'),
                          ),
                    const SizedBox(width: 8),
                    _activeTab == 1
                        ? FilledButton(
                            onPressed: () => setState(() => _activeTab = 1),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF1F7A5C),
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Khoa & Ngành'),
                          )
                        : OutlinedButton(
                            onPressed: () => setState(() => _activeTab = 1),
                            child: const Text('Khoa & Ngành'),
                          ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
    ];

    if (_isLoading) {
      children.add(
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 36),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    } else if (_errorMessage != null) {
      children.add(
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              _errorMessage!,
              style: const TextStyle(
                color: Color(0xFF9B1C1C),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      );
    } else if (_activeTab == 0) {
      children.add(_buildTwoColumnCurriculum(isWide));
    } else {
      children.add(_buildTwoColumnDeptAndMajor(isWide));
    }

    return AppLayout(
      title: 'Danh mục & Khung chương trình',
      currentIndex: 3,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(0, 14, 0, 24),
        children: children,
      ),
    );
  }
}
