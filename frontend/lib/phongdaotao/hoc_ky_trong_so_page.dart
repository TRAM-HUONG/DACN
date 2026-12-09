import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';
import '../layout/layout.dart';

class HocKyTrongSoPage extends StatefulWidget {
  const HocKyTrongSoPage({super.key});

  @override
  State<HocKyTrongSoPage> createState() {
    return _HocKyTrongSoPageState();
  }
}

class _HocKyTrongSoPageState extends State<HocKyTrongSoPage> {
  static const String _baseUrl =
      'https://dacn-onwe.onrender.com/api/hoc-ky-trong-so';
  static const int _pageSize = 5;

  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;
  String? _errorMessage;

  String _selectedNganh = '';
  String _selectedLopHC = '';
  String _selectedHocKy = '';
  bool _isSemesterLocked = false;

  // 0: Học kỳ | 1: Phân công GV & CVHT | 2: Thời khóa biểu (kèm Trọng số)
  int _activeTab = 0;

  var _majors = [];
  var _semesters = [];
  var _administrativeClasses = [];
  var _advisors = [];
  var _lecturers = [];
  var _courseSections = [];
  var _schedules = [];

  int _lhpPage = 1;
  int _advisorPage = 1;
  int _tkbPage = 1;

  @override
  void initState() {
    super.initState();
    _loadOverview(resetPages: true);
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

  Future<void> _loadOverview({bool resetPages = false}) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      if (resetPages) {
        _lhpPage = 1;
        _advisorPage = 1;
        _tkbPage = 1;
      }
    });

    try {
      final params = <String, String>{};
      if (_selectedNganh.isNotEmpty) params['maNganh'] = _selectedNganh;
      if (_selectedLopHC.isNotEmpty) params['maLopHanhChinh'] = _selectedLopHC;
      if (_selectedHocKy.isNotEmpty) params['maHocKy'] = _selectedHocKy;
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

        List _copyMapList(dynamic raw) {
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

        final nextMajors = _copyMapList(data['majors']);
        final nextSemesters = _copyMapList(data['semesters']);
        final nextClasses = _copyMapList(data['administrativeClasses']);
        final nextAdvisors = _copyMapList(data['advisors']);
        final nextLecturers = _copyMapList(data['lecturers']);
        final nextLhp = _copyMapList(data['courseSections']);
        final nextSchedules = _copyMapList(data['schedules']);
        final serverHocKy = data['selectedHocKy']?.toString() ?? '';

        setState(() {
          _majors = nextMajors;
          _semesters = nextSemesters;
          _administrativeClasses = nextClasses;
          _advisors = nextAdvisors;
          _lecturers = nextLecturers;
          _courseSections = nextLhp;
          _schedules = nextSchedules;
          _isSemesterLocked = data['isSemesterLocked'] == true;
          if (serverHocKy.isNotEmpty) {
            _selectedHocKy = serverHocKy;
          }
        });
      } else {
        setState(() {
          _errorMessage = body is Map && body['message'] != null
              ? body['message'].toString()
              : 'Không thể tải dữ liệu học kỳ và phân công.';
        });
      }
    } catch (_) {
      setState(() {
        _errorMessage = 'Không thể kết nối máy chủ backend (cổng 8080). Hãy kiểm tra dịch vụ.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  String _thuLabel(dynamic thu) {
    final n = int.tryParse(thu?.toString() ?? '') ?? 0;
    if (n == 8) return 'Chủ nhật';
    if (n >= 2 && n <= 7) return 'Thứ $n';
    return thu?.toString() ?? '';
  }

  String _semesterStatusLabel(String status) {
    if (status == 'DangDienRa') return 'Đang diễn ra (Hiện hành)';
    if (status == 'SapDienRa') return 'Sắp diễn ra';
    if (status == 'DaKetThuc') return 'Đã kết thúc (Chỉ xem)';
    return status;
  }

  Map? _findCourseSectionByCode(String code) {
    for (final s in _courseSections) {
      if (s['MaLopHocPhan']?.toString() == code) {
        return s as Map;
      }
    }
    return null;
  }

  List<DropdownMenuItem<String>> _buildMajorDropdownItems({
    bool includeAll = true,
  }) {
    final items = <DropdownMenuItem<String>>[];
    if (includeAll) {
      items.add(
        const DropdownMenuItem<String>(
          value: '',
          child: Text('Tất cả ngành học'),
        ),
      );
    }
    for (final m in _majors) {
      final code = m['MaNganh']?.toString() ?? '';
      final name = m['TenNganh']?.toString() ?? '';
      items.add(
        DropdownMenuItem<String>(
          value: code,
          child: Text('$code — $name', overflow: TextOverflow.ellipsis),
        ),
      );
    }
    return items;
  }

  List<DropdownMenuItem<String>> _buildClassDropdownItems({
    bool includeAll = true,
  }) {
    final items = <DropdownMenuItem<String>>[];
    if (includeAll) {
      items.add(
        const DropdownMenuItem<String>(
          value: '',
          child: Text('Tất cả lớp hành chính'),
        ),
      );
    }
    for (final c in _administrativeClasses) {
      final code = c['MaLopHanhChinh']?.toString() ?? '';
      final name = c['TenLopHanhChinh']?.toString() ?? '';
      items.add(
        DropdownMenuItem<String>(
          value: code,
          child: Text('$code — $name', overflow: TextOverflow.ellipsis),
        ),
      );
    }
    return items;
  }

  List<DropdownMenuItem<String>> _buildSemesterDropdownItems() {
    final items = <DropdownMenuItem<String>>[];
    for (final s in _semesters) {
      final code = s['MaHocKy']?.toString() ?? '';
      final name = s['TenHocKy']?.toString() ?? '';
      final st = s['TrangThaiHocKy']?.toString() ?? '';
      final suffix = st == 'DangDienRa'
          ? ' (Hiện hành)'
          : (st == 'DaKetThuc' ? ' (Đã kết thúc)' : '');
      items.add(
        DropdownMenuItem<String>(
          value: code,
          child: Text('$code — $name$suffix', overflow: TextOverflow.ellipsis),
        ),
      );
    }
    return items;
  }

  // ==================== DIALOG 1: HỌC KỲ ====================
  Future<void> _openSemesterDialog({Map? existing}) async {
    final isEdit = existing != null;
    final codeCtrl = TextEditingController(
      text: existing?['MaHocKy']?.toString() ?? '',
    );
    final nameCtrl = TextEditingController(
      text: existing?['TenHocKy']?.toString() ?? '',
    );
    final yearCtrl = TextEditingController(
      text: existing?['NamHoc']?.toString() ?? '2025-2026',
    );
    final startCtrl = TextEditingController(
      text: existing?['NgayBatDau']?.toString() ?? '',
    );
    final endCtrl = TextEditingController(
      text: existing?['NgayKetThuc']?.toString() ?? '',
    );
    var statusVal = existing?['TrangThaiHocKy']?.toString() ?? 'SapDienRa';
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFFFCFDFC),
              title: Text(
                isEdit ? 'Cập nhật học kỳ' : 'Tạo học kỳ mới',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F382A),
                ),
              ),
              content: SizedBox(
                width: 430,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: codeCtrl,
                        enabled: !isEdit,
                        decoration: const InputDecoration(
                          labelText: 'Mã học kỳ *',
                          hintText: 'VD: 20261',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Tên học kỳ *',
                          hintText: 'VD: Học kỳ 1 năm học 2026 - 2027',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: yearCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Năm học *',
                          hintText: 'VD: 2026-2027',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: startCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Ngày bắt đầu',
                                hintText: 'YYYY-MM-DD',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: endCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Ngày kết thúc',
                                hintText: 'YYYY-MM-DD',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: statusVal,
                        decoration: const InputDecoration(
                          labelText: 'Trạng thái học kỳ',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'DangDienRa',
                            child: Text('Đang diễn ra (Học kỳ hiện hành)'),
                          ),
                          DropdownMenuItem(
                            value: 'SapDienRa',
                            child: Text('Sắp diễn ra'),
                          ),
                          DropdownMenuItem(
                            value: 'DaKetThuc',
                            child: Text('Đã kết thúc'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            setDialogState(() {
                              statusVal = v;
                            });
                          }
                        },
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
                          setDialogState(() {
                            saving = true;
                          });
                          try {
                            final res = await http.post(
                              Uri.parse('$_baseUrl/hoc-ky'),
                              headers: _headers(),
                              body: jsonEncode({
                                'maHocKy': codeCtrl.text.trim(),
                                'tenHocKy': nameCtrl.text.trim(),
                                'namHoc': yearCtrl.text.trim(),
                                'ngayBatDau': startCtrl.text.trim(),
                                'ngayKetThuc': endCtrl.text.trim(),
                                'trangThaiHocKy': statusVal,
                              }),
                            );
                            final resBody = jsonDecode(res.body);
                            if (res.statusCode == 200) {
                              if (ctx.mounted) Navigator.pop(ctx);
                              _selectedHocKy = codeCtrl.text.trim();
                              _showSnack(
                                resBody is Map && resBody['message'] != null
                                    ? resBody['message'].toString()
                                    : 'Đã lưu học kỳ.',
                              );
                              await _loadOverview(resetPages: true);
                            } else {
                              _showSnack(
                                resBody is Map && resBody['message'] != null
                                    ? resBody['message'].toString()
                                    : 'Không thể lưu học kỳ.',
                                isError: true,
                              );
                            }
                          } catch (_) {
                            _showSnack(
                              'Lỗi kết nối khi lưu học kỳ.',
                              isError: true,
                            );
                          } finally {
                            if (ctx.mounted) {
                              setDialogState(() {
                                saving = false;
                              });
                            }
                          }
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1F7A5C),
                  ),
                  child: const Text('Lưu học kỳ'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _setActiveSemester(String maHocKy) async {
    try {
      final res = await http.patch(
        Uri.parse('$_baseUrl/hoc-ky/$maHocKy/hien-hanh'),
        headers: _headers(),
      );
      final resBody = jsonDecode(res.body);
      if (res.statusCode == 200) {
        _selectedHocKy = maHocKy;
        _showSnack('Đã đặt $maHocKy làm học kỳ hiện hành.');
        await _loadOverview(resetPages: true);
      } else {
        _showSnack(
          resBody is Map && resBody['message'] != null
              ? resBody['message'].toString()
              : 'Không thể cập nhật học kỳ hiện hành.',
          isError: true,
        );
      }
    } catch (_) {
      _showSnack('Lỗi kết nối khi đặt học kỳ hiện hành.', isError: true);
    }
  }

  // ==================== DIALOG 2: TRỌNG SỐ NGAY TẠI DÒNG LỊCH TKB ====================
  Future<void> _openScheduleWeightDialog(Map scheduleItem) async {
    final maHocKy = scheduleItem['MaHocKy']?.toString() ?? _selectedHocKy;
    final maMonHoc = scheduleItem['MaMonHoc']?.toString() ?? '';
    final tenMonHoc = scheduleItem['TenMonHoc']?.toString() ?? maMonHoc;

    if (maMonHoc.isEmpty || maHocKy.isEmpty) {
      _showSnack('Thiếu thông tin môn học hoặc học kỳ.', isError: true);
      return;
    }

    final gkCtrl = TextEditingController(
      text: scheduleItem['TrongSoGiuaKy'] != null
          ? scheduleItem['TrongSoGiuaKy'].toString().replaceAll('.00', '')
          : '30',
    );
    final ckCtrl = TextEditingController(
      text: scheduleItem['TrongSoCuoiKy'] != null
          ? scheduleItem['TrongSoCuoiKy'].toString().replaceAll('.00', '')
          : '70',
    );
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFFFCFDFC),
              title: Text(
                'Thêm trọng số — $maMonHoc (HK $maHocKy)',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F382A),
                ),
              ),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      tenMonHoc,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: gkCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Giữa kỳ (%) *',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: ckCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Cuối kỳ (%) *',
                            ),
                          ),
                        ),
                      ],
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
                          setDialogState(() {
                            saving = true;
                          });
                          try {
                            final res = await http.post(
                              Uri.parse('$_baseUrl/trong-so'),
                              headers: _headers(),
                              body: jsonEncode({
                                'maHocKy': maHocKy,
                                'maMonHoc': maMonHoc,
                                'trongSoChuyenCan': 0,
                                'trongSoGiuaKy':
                                    int.tryParse(gkCtrl.text.trim()) ?? 0,
                                'trongSoCuoiKy':
                                    int.tryParse(ckCtrl.text.trim()) ?? 0,
                              }),
                            );
                            final resBody = jsonDecode(res.body);
                            if (res.statusCode == 200 ||
                                res.statusCode == 201) {
                              if (ctx.mounted) Navigator.pop(ctx);
                              _showSnack(
                                resBody is Map && resBody['message'] != null
                                    ? resBody['message'].toString()
                                    : 'Đã lưu trọng số môn học.',
                              );
                              await _loadOverview(resetPages: false);
                            } else {
                              _showSnack(
                                resBody is Map && resBody['message'] != null
                                    ? resBody['message'].toString()
                                    : 'Không thể lưu trọng số.',
                                isError: true,
                              );
                            }
                          } catch (_) {
                            _showSnack(
                              'Lỗi kết nối khi lưu trọng số.',
                              isError: true,
                            );
                          } finally {
                            if (ctx.mounted) {
                              setDialogState(() {
                                saving = false;
                              });
                            }
                          }
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1F7A5C),
                  ),
                  child: const Text('Lưu trọng số'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ==================== DIALOG 3: PHÂN CÔNG GIẢNG VIÊN ====================
  Future<void> _openAssignLecturerDialog(Map lhp) async {
    final maLhp = lhp['MaLopHocPhan']?.toString() ?? '';
    final tenLhp = lhp['TenLopHocPhan']?.toString() ?? maLhp;
    var selectedGv = lhp['MaGiangVien']?.toString() ?? '';
    final roomCtrl = TextEditingController(
      text: lhp['PhongHoc']?.toString() ?? '',
    );
    var saving = false;

    final gvItems = <DropdownMenuItem<String>>[
      const DropdownMenuItem<String>(
        value: '',
        child: Text('-- Chưa phân công giảng viên --'),
      ),
    ];
    for (final gv in _lecturers) {
      final id = gv['MaNguoiDung']?.toString() ?? '';
      final name = gv['HoTen']?.toString() ?? '';
      gvItems.add(
        DropdownMenuItem<String>(
          value: id,
          child: Text('$name ($id)', overflow: TextOverflow.ellipsis),
        ),
      );
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFFFCFDFC),
              title: Text(
                'Phân công Giảng viên — $maLhp',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F382A),
                ),
              ),
              content: SizedBox(
                width: 430,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      tenLhp,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: gvItems.any((it) => it.value == selectedGv)
                          ? selectedGv
                          : '',
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Giảng viên bộ môn phụ trách',
                      ),
                      items: gvItems,
                      onChanged: (v) {
                        setDialogState(() {
                          selectedGv = v ?? '';
                        });
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: roomCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Phòng học mặc định (tùy chọn)',
                        hintText: 'VD: B203',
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
                          setDialogState(() {
                            saving = true;
                          });
                          try {
                            final res = await http.patch(
                              Uri.parse(
                                '$_baseUrl/lop-hoc-phan/$maLhp/giang-vien',
                              ),
                              headers: _headers(),
                              body: jsonEncode({
                                'maGiangVien': selectedGv,
                                'phongHoc': roomCtrl.text.trim(),
                              }),
                            );
                            final resBody = jsonDecode(res.body);
                            if (res.statusCode == 200) {
                              if (ctx.mounted) Navigator.pop(ctx);
                              _showSnack(
                                resBody is Map && resBody['message'] != null
                                    ? resBody['message'].toString()
                                    : 'Đã phân công giảng viên.',
                              );
                              await _loadOverview(resetPages: false);
                            } else {
                              _showSnack(
                                resBody is Map && resBody['message'] != null
                                    ? resBody['message'].toString()
                                    : 'Không thể phân công giảng viên.',
                                isError: true,
                              );
                            }
                          } catch (_) {
                            _showSnack(
                              'Lỗi kết nối khi phân công giảng viên.',
                              isError: true,
                            );
                          } finally {
                            if (ctx.mounted) {
                              setDialogState(() {
                                saving = false;
                              });
                            }
                          }
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1F7A5C),
                  ),
                  child: const Text('Lưu phân công'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ==================== DIALOG 4: PHÂN CÔNG CỐ VẤN HỌC TẬP ====================
  Future<void> _openAssignAdvisorDialog(Map cls) async {
    final maLop = cls['MaLopHanhChinh']?.toString() ?? '';
    final tenLop = cls['TenLopHanhChinh']?.toString() ?? maLop;
    var selectedCv = cls['MaCoVanHocTap']?.toString() ?? '';
    var saving = false;

    final cvItems = <DropdownMenuItem<String>>[
      const DropdownMenuItem<String>(
        value: '',
        child: Text('-- Chưa phân công cố vấn --'),
      ),
    ];
    for (final cv in _advisors) {
      final id = cv['MaNguoiDung']?.toString() ?? '';
      final name = cv['HoTen']?.toString() ?? '';
      cvItems.add(
        DropdownMenuItem<String>(
          value: id,
          child: Text('$name ($id)', overflow: TextOverflow.ellipsis),
        ),
      );
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFFFCFDFC),
              title: Text(
                'Phân công Cố vấn học tập — $maLop',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F382A),
                ),
              ),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      tenLop,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: cvItems.any((it) => it.value == selectedCv)
                          ? selectedCv
                          : '',
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Giảng viên / Cố vấn học tập',
                      ),
                      items: cvItems,
                      onChanged: (v) {
                        setDialogState(() {
                          selectedCv = v ?? '';
                        });
                      },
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
                          setDialogState(() {
                            saving = true;
                          });
                          try {
                            final res = await http.patch(
                              Uri.parse(
                                '$_baseUrl/lop-hanh-chinh/$maLop/co-van',
                              ),
                              headers: _headers(),
                              body: jsonEncode({
                                'maCoVanHocTap': selectedCv,
                                'maHocKy': _selectedHocKy,
                              }),
                            );
                            final resBody = jsonDecode(res.body);
                            if (res.statusCode == 200) {
                              if (ctx.mounted) Navigator.pop(ctx);
                              _showSnack('Đã phân công cố vấn học tập.');
                              await _loadOverview(resetPages: false);
                            } else {
                              _showSnack(
                                resBody is Map && resBody['message'] != null
                                    ? resBody['message'].toString()
                                    : 'Không thể phân công cố vấn học tập.',
                                isError: true,
                              );
                            }
                          } catch (_) {
                            _showSnack(
                              'Lỗi kết nối khi phân công cố vấn.',
                              isError: true,
                            );
                          } finally {
                            if (ctx.mounted) {
                              setDialogState(() {
                                saving = false;
                              });
                            }
                          }
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1F7A5C),
                  ),
                  child: const Text('Lưu phân công'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ==================== DIALOG 5: SẮP THỜI KHÓA BIỂU ====================
  Future<void> _openScheduleDialog({Map? editingItem}) async {
    if (_courseSections.isEmpty) {
      _showSnack(
        'Chưa có lớp học phần nào trong học kỳ này để sắp thời khóa biểu.',
        isError: true,
      );
      return;
    }

    final isEdit = editingItem != null;
    final maLich = isEdit
        ? (int.tryParse(editingItem['MaLich']?.toString() ?? '0') ?? 0)
        : 0;

    var selectedLhp =
        editingItem?['MaLopHocPhan']?.toString() ??
        (_courseSections.first['MaLopHocPhan']?.toString() ?? '');
    var thu =
        int.tryParse(editingItem?['ThuTrongTuan']?.toString() ?? '2') ?? 2;
    if (thu < 2 || thu > 8) thu = 2;

    final startCtrl = TextEditingController(
      text: editingItem?['TietBatDau']?.toString() ?? '1',
    );
    final countCtrl = TextEditingController(
      text: editingItem?['SoTiet']?.toString() ?? '3',
    );
    final initialLhpObj = _findCourseSectionByCode(selectedLhp);
    final roomCtrl = TextEditingController(
      text:
          editingItem?['PhongHoc']?.toString() ??
          (initialLhpObj?['PhongHoc']?.toString() ?? ''),
    );
    final noteCtrl = TextEditingController(
      text: editingItem?['GhiChu']?.toString() ?? '',
    );
    var saving = false;

    final lhpItems = <DropdownMenuItem<String>>[];
    for (final s in _courseSections) {
      final code = s['MaLopHocPhan']?.toString() ?? '';
      final name = s['TenLopHocPhan']?.toString() ?? '';
      lhpItems.add(
        DropdownMenuItem<String>(
          value: code,
          child: Text('$code — $name', overflow: TextOverflow.ellipsis),
        ),
      );
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final currentLhp = _findCourseSectionByCode(selectedLhp);
            final gvName = currentLhp?['TenGiangVien']?.toString() ?? '';
            final lopHc = currentLhp?['MaLopHanhChinh']?.toString() ?? '';

            return AlertDialog(
              backgroundColor: const Color(0xFFFCFDFC),
              title: Text(
                isEdit ? 'Sửa tiết thời khóa biểu' : 'Sắp tiết thời khóa biểu',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F382A),
                ),
              ),
              content: SizedBox(
                width: 450,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        value: lhpItems.any((it) => it.value == selectedLhp)
                            ? selectedLhp
                            : (lhpItems.isNotEmpty
                                  ? lhpItems.first.value
                                  : null),
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Lớp học phần *',
                        ),
                        items: lhpItems,
                        onChanged: isEdit
                            ? null
                            : (v) {
                                if (v != null) {
                                  final obj = _findCourseSectionByCode(v);
                                  setDialogState(() {
                                    selectedLhp = v;
                                    if (roomCtrl.text.trim().isEmpty &&
                                        obj?['PhongHoc'] != null) {
                                      roomCtrl.text = obj!['PhongHoc']
                                          .toString();
                                    }
                                  });
                                }
                              },
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF2F9F5),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFC6E3D5)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Giảng viên theo học phần: ${gvName.isNotEmpty ? gvName : "Chưa phân công"}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: gvName.isNotEmpty
                                    ? const Color(0xFF065F46)
                                    : const Color(0xFF92400E),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Lớp hành chính: ${lopHc.isNotEmpty ? lopHc : "Chưa gắn lớp"}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        value: thu,
                        decoration: const InputDecoration(
                          labelText: 'Thứ trong tuần *',
                        ),
                        items: const [
                          DropdownMenuItem(value: 2, child: Text('Thứ 2')),
                          DropdownMenuItem(value: 3, child: Text('Thứ 3')),
                          DropdownMenuItem(value: 4, child: Text('Thứ 4')),
                          DropdownMenuItem(value: 5, child: Text('Thứ 5')),
                          DropdownMenuItem(value: 6, child: Text('Thứ 6')),
                          DropdownMenuItem(value: 7, child: Text('Thứ 7')),
                          DropdownMenuItem(value: 8, child: Text('Chủ nhật')),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            setDialogState(() {
                              thu = v;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: startCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Tiết bắt đầu (1–15) *',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: countCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Số tiết (1–6) *',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: roomCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Phòng học',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: noteCtrl,
                        decoration: const InputDecoration(labelText: 'Ghi chú'),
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
                          setDialogState(() {
                            saving = true;
                          });
                          try {
                            final bodyPayload = jsonEncode({
                              if (isEdit) 'maLich': maLich,
                              'maLopHocPhan': selectedLhp,
                              'thuTrongTuan': thu,
                              'tietBatDau':
                                  int.tryParse(startCtrl.text.trim()) ?? 1,
                              'soTiet':
                                  int.tryParse(countCtrl.text.trim()) ?? 2,
                              'phongHoc': roomCtrl.text.trim(),
                              'ghiChu': noteCtrl.text.trim(),
                            });

                            final res = isEdit
                                ? await http.put(
                                    Uri.parse(
                                      '$_baseUrl/thoi-khoa-bieu/$maLich',
                                    ),
                                    headers: _headers(),
                                    body: bodyPayload,
                                  )
                                : await http.post(
                                    Uri.parse('$_baseUrl/thoi-khoa-bieu'),
                                    headers: _headers(),
                                    body: bodyPayload,
                                  );

                            final resBody = jsonDecode(res.body);
                            if (res.statusCode == 200 ||
                                res.statusCode == 201) {
                              if (ctx.mounted) Navigator.pop(ctx);
                              _showSnack(
                                resBody is Map && resBody['message'] != null
                                    ? resBody['message'].toString()
                                    : 'Đã lưu thời khóa biểu.',
                              );
                              await _loadOverview(resetPages: false);
                            } else {
                              _showSnack(
                                resBody is Map && resBody['message'] != null
                                    ? resBody['message'].toString()
                                    : 'Không thể lưu thời khóa biểu.',
                                isError: true,
                              );
                            }
                          } catch (_) {
                            _showSnack(
                              'Lỗi kết nối khi lưu thời khóa biểu.',
                              isError: true,
                            );
                          } finally {
                            if (ctx.mounted) {
                              setDialogState(() {
                                saving = false;
                              });
                            }
                          }
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1F7A5C),
                  ),
                  child: Text(isEdit ? 'Cập nhật' : 'Lưu lịch'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _deleteSchedule(int maLich) async {
    try {
      final res = await http.delete(
        Uri.parse('$_baseUrl/thoi-khoa-bieu/$maLich'),
        headers: _headers(),
      );
      final resBody = jsonDecode(res.body);
      if (res.statusCode == 200) {
        _showSnack('Đã xóa tiết khỏi thời khóa biểu.');
        await _loadOverview(resetPages: false);
      } else {
        _showSnack(
          resBody is Map && resBody['message'] != null
              ? resBody['message'].toString()
              : 'Không thể xóa tiết học.',
          isError: true,
        );
      }
    } catch (_) {
      _showSnack('Lỗi kết nối khi xóa tiết học.', isError: true);
    }
  }

  Widget _buildPager({
    required int totalItems,
    required int currentPage,
    required ValueChanged<int> onPageChanged,
  }) {
    if (totalItems <= _pageSize) return const SizedBox.shrink();
    final totalPages = (totalItems + _pageSize - 1) ~/ _pageSize;
    final safePage = currentPage.clamp(1, totalPages);

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        runAlignment: WrapAlignment.center,
        spacing: 8,
        children: [
          Text(
            'Trang $safePage / $totalPages ($totalItems mục)',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          Wrap(
            spacing: 6,
            children: [
              OutlinedButton(
                onPressed: safePage > 1
                    ? () => onPageChanged(safePage - 1)
                    : null,
                child: const Text('Trước'),
              ),
              OutlinedButton(
                onPressed: safePage < totalPages
                    ? () => onPageChanged(safePage + 1)
                    : null,
                child: const Text('Sau'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==================== TAB 1: CHỈ HỌC KỲ ====================
  Widget _buildSemesterTab(ColorScheme colors) {
    return Card(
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
                  'Danh sách Học kỳ (${_semesters.length})',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: colors.onSurface,
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _openSemesterDialog(),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1F7A5C),
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('Thêm học kỳ'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final s in _semesters)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: s['MaHocKy']?.toString() == _selectedHocKy
                      ? const Color(0xFFE7F5EE)
                      : const Color(0xFFFCFDFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: s['MaHocKy']?.toString() == _selectedHocKy
                        ? const Color(0xFF1F7A5C)
                        : const Color(0xFFD8E6DF),
                  ),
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
                          '${s['MaHocKy']} — ${s['TenHocKy']}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                        Text(
                          'Năm học: ${s['NamHoc']} • ${_semesterStatusLabel(s['TrangThaiHocKy']?.toString() ?? '')}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 6,
                      children: [
                        if (s['TrangThaiHocKy']?.toString() != 'DangDienRa')
                          OutlinedButton(
                            onPressed: () => _setActiveSemester(
                              s['MaHocKy']?.toString() ?? '',
                            ),
                            child: const Text('Đặt hiện hành'),
                          ),
                        OutlinedButton.icon(
                          onPressed: () => _openSemesterDialog(existing: s),
                          icon: const Icon(Icons.edit_outlined, size: 15),
                          label: const Text('Sửa'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ==================== TAB 2: PHÂN CÔNG (CHỈ PHÂN CÔNG, KHÔNG SẮP LỊCH) ====================
  Widget _buildAssignmentOnlyTab(ColorScheme colors, bool isWide) {
    final totalLhp = _courseSections.length;
    final totalLhpPages = totalLhp <= _pageSize
        ? 1
        : (totalLhp + _pageSize - 1) ~/ _pageSize;
    final safeLhpPage = _lhpPage.clamp(1, totalLhpPages);
    final lhpStart = (safeLhpPage - 1) * _pageSize;
    var lhpEnd = lhpStart + _pageSize;
    if (lhpEnd > totalLhp) lhpEnd = totalLhp;
    final pagedLhp = totalLhp == 0
        ? []
        : _courseSections.sublist(lhpStart, lhpEnd);

    final lecturerCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Phân công Giảng viên bộ môn — HK $_selectedHocKy ($totalLhp lớp học phần)',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Chỉ phân công giảng viên phụ trách từng lớp học phần (lịch học & trọng số thao tác ở mục Thời khóa biểu).',
              style: TextStyle(fontSize: 12, color: Color(0xFF4B5E57)),
            ),
            const SizedBox(height: 10),
            if (pagedLhp.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Không có lớp học phần nào theo bộ lọc hiện tại.'),
              )
            else
              for (final lhp in pagedLhp)
                Container(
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
                            '${lhp['TenLopHocPhan']} (${lhp['MaLopHocPhan']})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Lớp HC: ${lhp['MaLopHanhChinh'] ?? '—'} • Giảng viên: ${lhp['TenGiangVien'] ?? 'Chưa phân công'}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: lhp['TenGiangVien'] != null
                                  ? const Color(0xFF065F46)
                                  : const Color(0xFF92400E),
                            ),
                          ),
                        ],
                      ),
                      if (!_isSemesterLocked)
                        FilledButton.tonalIcon(
                          onPressed: () => _openAssignLecturerDialog(lhp),
                          icon: const Icon(
                            Icons.person_add_alt_1_rounded,
                            size: 16,
                          ),
                          label: const Text('Phân công GV'),
                        ),
                    ],
                  ),
                ),
            _buildPager(
              totalItems: totalLhp,
              currentPage: safeLhpPage,
              onPageChanged: (p) => setState(() => _lhpPage = p),
            ),
          ],
        ),
      ),
    );

    final totalCls = _administrativeClasses.length;
    final totalClsPages = totalCls <= _pageSize
        ? 1
        : (totalCls + _pageSize - 1) ~/ _pageSize;
    final safeClsPage = _advisorPage.clamp(1, totalClsPages);
    final clsStart = (safeClsPage - 1) * _pageSize;
    var clsEnd = clsStart + _pageSize;
    if (clsEnd > totalCls) clsEnd = totalCls;
    final pagedClasses = totalCls == 0
        ? []
        : _administrativeClasses.sublist(clsStart, clsEnd);

    final advisorCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Phân công Giáo viên Cố vấn học tập ($totalCls lớp hành chính)',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 10),
            if (pagedClasses.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Không có lớp hành chính nào.'),
              )
            else
              for (final cls in pagedClasses)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFCFDFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFD8E6DF)),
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
                            '${cls['MaLopHanhChinh']} — ${cls['TenLopHanhChinh']}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Cố vấn học tập: ${cls['TenCoVanHocTap'] ?? 'Chưa phân công'}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: cls['TenCoVanHocTap'] != null
                                  ? const Color(0xFF065F46)
                                  : const Color(0xFF92400E),
                            ),
                          ),
                        ],
                      ),
                      if (!_isSemesterLocked)
                        OutlinedButton.icon(
                          onPressed: () => _openAssignAdvisorDialog(cls),
                          icon: const Icon(
                            Icons.supervisor_account_outlined,
                            size: 16,
                          ),
                          label: const Text('Phân công CVHT'),
                        ),
                    ],
                  ),
                ),
            _buildPager(
              totalItems: totalCls,
              currentPage: safeClsPage,
              onPageChanged: (p) => setState(() => _advisorPage = p),
            ),
          ],
        ),
      ),
    );

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 6, child: lecturerCard),
          const SizedBox(width: 12),
          Expanded(flex: 6, child: advisorCard),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [lecturerCard, const SizedBox(height: 12), advisorCard],
    );
  }

  // ==================== TAB 3: THỜI KHÓA BIỂU & TRỌNG SỐ ====================
  Widget _buildScheduleTab(ColorScheme colors) {
    final totalTkb = _schedules.length;
    final totalTkbPages = totalTkb <= _pageSize
        ? 1
        : (totalTkb + _pageSize - 1) ~/ _pageSize;
    final safeTkbPage = _tkbPage.clamp(1, totalTkbPages);
    final tkbStart = (safeTkbPage - 1) * _pageSize;
    var tkbEnd = tkbStart + _pageSize;
    if (tkbEnd > totalTkb) tkbEnd = totalTkb;
    final pagedSchedules = totalTkb == 0
        ? []
        : _schedules.sublist(tkbStart, tkbEnd);

    return Card(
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
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Thời khóa biểu & Trọng số — HK $_selectedHocKy ($totalTkb tiết học)',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Sắp lịch xong bấm Trọng số ngay trên tiết lịch để thêm/sửa trọng số điểm cho môn học đó.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF4B5E57)),
                    ),
                  ],
                ),
                FilledButton.icon(
                  onPressed: _isSemesterLocked
                      ? null
                      : () => _openScheduleDialog(),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1F7A5C),
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.calendar_month_rounded, size: 17),
                  label: const Text('Sắp tiết học'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (pagedSchedules.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  'Chưa có tiết thời khóa biểu nào trong học kỳ này.',
                ),
              )
            else
              for (final item in pagedSchedules)
                Builder(
                  builder: (context) {
                    final thuText = _thuLabel(item['ThuTrongTuan']);
                    final tietBd =
                        int.tryParse(item['TietBatDau']?.toString() ?? '1') ??
                        1;
                    final soTiet =
                        int.tryParse(item['SoTiet']?.toString() ?? '2') ?? 2;
                    final tietKt = tietBd + soTiet - 1;
                    final gv =
                        item['TenGiangVien']?.toString() ?? 'Chưa phân công';
                    final lopHc = item['MaLopHanhChinh']?.toString() ?? '—';
                    final phong = item['PhongHoc']?.toString() ?? '—';
                    final maLich =
                        int.tryParse(item['MaLich']?.toString() ?? '0') ?? 0;
                    final hasWeight =
                        item['TrongSoGiuaKy'] != null &&
                        item['TrongSoCuoiKy'] != null;
                    final weightText = hasWeight
                        ? 'GK ${item['TrongSoGiuaKy'].toString().replaceAll('.00', '')}% - CK ${item['TrongSoCuoiKy'].toString().replaceAll('.00', '')}%'
                        : 'Chưa có trọng số';

                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(11),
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
                                '$thuText • Tiết $tietBd–$tietKt ($soTiet tiết)',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: Color(0xFF0F382A),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${item['TenLopHocPhan']} (${item['MaLopHocPhan']})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Lớp HC: $lopHc • Phòng: $phong • GV: $gv',
                                style: const TextStyle(fontSize: 12),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Trọng số môn (${item['MaMonHoc']}): $weightText',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: hasWeight
                                      ? const Color(0xFF065F46)
                                      : const Color(0xFF92400E),
                                ),
                              ),
                            ],
                          ),
                          if (!_isSemesterLocked)
                            Wrap(
                              spacing: 6,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      _openScheduleWeightDialog(item),
                                  icon: const Icon(
                                    Icons.tune_rounded,
                                    size: 15,
                                  ),
                                  label: const Text('Trọng số'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      _openScheduleDialog(editingItem: item),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 15,
                                  ),
                                  label: const Text('Sửa lịch'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _deleteSchedule(maLich),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFF9B1C1C),
                                  ),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 15,
                                  ),
                                  label: const Text('Xóa'),
                                ),
                              ],
                            ),
                        ],
                      ),
                    );
                  },
                ),
            _buildPager(
              totalItems: totalTkb,
              currentPage: safeTkbPage,
              onPageChanged: (p) => setState(() => _tkbPage = p),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isWide = MediaQuery.sizeOf(context).width >= 860;

    final majorItems = _buildMajorDropdownItems(includeAll: true);
    final majorVal = majorItems.any((it) => it.value == _selectedNganh)
        ? _selectedNganh
        : '';

    final classItems = _buildClassDropdownItems(includeAll: true);
    final classVal = classItems.any((it) => it.value == _selectedLopHC)
        ? _selectedLopHC
        : '';

    final semesterItems = _buildSemesterDropdownItems();
    final semesterVal = semesterItems.any((it) => it.value == _selectedHocKy)
        ? _selectedHocKy
        : (semesterItems.isNotEmpty ? semesterItems.first.value : null);

    final children = <Widget>[
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Quản lý Học kỳ, Phân công & Thời khóa biểu',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: isWide ? 220 : double.infinity,
                    child: DropdownButtonFormField<String>(
                      value: majorVal,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Ngành học',
                        isDense: true,
                        filled: true,
                        fillColor: const Color(0xFFF2F9F5),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFFC6E3D5),
                          ),
                        ),
                      ),
                      items: majorItems,
                      onChanged: (v) {
                        setState(() {
                          _selectedNganh = v ?? '';
                          _selectedLopHC = '';
                        });
                        _loadOverview(resetPages: true);
                      },
                    ),
                  ),
                  SizedBox(
                    width: isWide ? 220 : double.infinity,
                    child: DropdownButtonFormField<String>(
                      value: classVal,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Lớp hành chính',
                        isDense: true,
                        filled: true,
                        fillColor: const Color(0xFFF2F9F5),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFFC6E3D5),
                          ),
                        ),
                      ),
                      items: classItems,
                      onChanged: (v) {
                        setState(() {
                          _selectedLopHC = v ?? '';
                        });
                        _loadOverview(resetPages: true);
                      },
                    ),
                  ),
                  SizedBox(
                    width: isWide ? 240 : double.infinity,
                    child: DropdownButtonFormField<String>(
                      value: semesterVal,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Học kỳ',
                        isDense: true,
                        filled: true,
                        fillColor: const Color(0xFFF2F9F5),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFFC6E3D5),
                          ),
                        ),
                      ),
                      items: semesterItems,
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _selectedHocKy = v;
                          });
                          _loadOverview(resetPages: true);
                        }
                      },
                    ),
                  ),
                  SizedBox(
                    width: isWide ? 210 : double.infinity,
                    child: TextField(
                      controller: _searchController,
                      onSubmitted: (_) => _loadOverview(resetPages: true),
                      decoration: InputDecoration(
                        hintText: 'Tìm học phần, giảng viên...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        isDense: true,
                        filled: true,
                        fillColor: const Color(0xFFF2F9F5),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFFC6E3D5),
                          ),
                        ),
                      ),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _loadOverview(resetPages: true),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Lọc'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _activeTab == 0
                      ? FilledButton(
                          onPressed: () => setState(() => _activeTab = 0),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF1F7A5C),
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('1. Học kỳ'),
                        )
                      : OutlinedButton(
                          onPressed: () => setState(() => _activeTab = 0),
                          child: const Text('1. Học kỳ'),
                        ),
                  _activeTab == 1
                      ? FilledButton(
                          onPressed: () => setState(() => _activeTab = 1),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF1F7A5C),
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('2. Phân công GV & CVHT'),
                        )
                      : OutlinedButton(
                          onPressed: () => setState(() => _activeTab = 1),
                          child: const Text('2. Phân công GV & CVHT'),
                        ),
                  _activeTab == 2
                      ? FilledButton(
                          onPressed: () => setState(() => _activeTab = 2),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF1F7A5C),
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('3. Thời khóa biểu & Trọng số'),
                        )
                      : OutlinedButton(
                          onPressed: () => setState(() => _activeTab = 2),
                          child: const Text('3. Thời khóa biểu & Trọng số'),
                        ),
                ],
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
      children.add(_buildSemesterTab(colors));
    } else if (_activeTab == 1) {
      children.add(_buildAssignmentOnlyTab(colors, isWide));
    } else {
      children.add(_buildScheduleTab(colors));
    }

    return AppLayout(
      title: 'Học kỳ, Phân công & Thời khóa biểu',
      currentIndex: 2,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(0, 14, 0, 24),
        children: children,
      ),
    );
  }
}
