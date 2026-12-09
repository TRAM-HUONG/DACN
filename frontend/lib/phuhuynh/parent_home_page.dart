import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';
import '../services/socket_service.dart';
import 'parent_notices_page.dart';
import 'parent_warnings_page.dart';

class ParentHomePage extends StatefulWidget {
  const ParentHomePage({super.key});

  @override
  State createState() {
    return _ParentHomePageState();
  }
}

class _ParentHomePageState extends State {
  static const Color _bgDarkEmerald = Color(0xFF14362B);
  static const Color _cardEmerald = Color(0xFF1D493B);
  static const Color _cardElevated = Color(0xFF255B4A);
  static const Color _borderEmerald = Color(0xFF397A64);
  static const Color _accentMint = Color(0xFF6EE7B7);
  static const Color _accentGold = Color(0xFFFCD34D);
  static const Color _textLight = Color(0xFFECFDF5);
  static const Color _textMuted = Color(0xFFA7F3D0);

  static const String _apiBase = 'https://dacn-onwe.onrender.com/api';

  bool _isLoading = true;
  String? _errorMessage;

  var _children = [];
  var _activeStudent = {};
  var _semesters = [];
  var _grades = [];
  var _schedule = [];
  var _warnings = [];
  var _notices = [];

  String? _selectedMssv;
  String? _selectedSemester;
  String? _loadedParentId;

  StreamSubscription? _notifSub;

  Map _asMap(dynamic v) {
    if (v is Map) {
      final out = {};
      v.forEach((k, val) {
        out[k.toString()] = val;
      });
      return out;
    }
    return {};
  }

  List _asMapList(dynamic v) {
    final out = [];
    if (v is Iterable) {
      for (final item in v) {
        if (item is Map) {
          out.add(_asMap(item));
        }
      }
    }
    return out;
  }

  List _collectSemesterCodes() {
    final codes = [];
    void addCode(dynamic raw) {
      if (raw == null) return;
      final s = raw.toString().trim();
      if (s.isNotEmpty && !codes.contains(s)) {
        codes.add(s);
      }
    }

    for (final s in _semesters) {
      addCode(_asMap(s)['MaHocKy']);
    }
    for (final g in _grades) {
      addCode(_asMap(g)['MaHocKy']);
    }
    for (final t in _schedule) {
      addCode(_asMap(t)['MaHocKy']);
    }
    return codes;
  }

  @override
  void initState() {
    super.initState();
    AuthSession.instance.addListener(_onSessionChanged);
    _bindSocket();
    _fetchDashboard();
  }

  @override
  void dispose() {
    _notifSub?.cancel();
    AuthSession.instance.removeListener(_onSessionChanged);
    super.dispose();
  }

  void _bindSocket() {
    final parentId = (AuthSession.instance.userCode ?? '').trim();
    if (parentId.isNotEmpty) {
      SocketService.instance.connect(parentId);
    }
    _notifSub?.cancel();
    _notifSub = SocketService.instance.onNotification.listen((data) {
      if (!mounted) return;
      _fetchDashboard(maSinhVien: _selectedMssv);
      final mapData = _asMap(data);
      final title = (mapData['title'] ?? 'Thông báo học vụ mới').toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('🔔 $title'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    });
  }

  void _onSessionChanged() {
    final parentId = (AuthSession.instance.userCode ?? '').trim();
    if (parentId.isEmpty) {
      SocketService.instance.disconnect();
      if (!mounted) return;
      setState(() {
        _loadedParentId = null;
        _children = [];
        _activeStudent = {};
        _semesters = [];
        _grades = [];
        _schedule = [];
        _warnings = [];
        _notices = [];
        _selectedMssv = null;
        _selectedSemester = null;
        _isLoading = false;
      });
      return;
    }
    SocketService.instance.connect(parentId);
    if (parentId != _loadedParentId) {
      _fetchDashboard(maSinhVien: _selectedMssv);
    }
  }

  Future _fetchDashboard({String? maSinhVien}) async {
    final parentId = (AuthSession.instance.userCode ?? '').trim();
    if (parentId.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Không tìm thấy Mã phụ huynh trong phiên đăng nhập.';
      });
      return;
    }

    SocketService.instance.connect(parentId);

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final query = (maSinhVien != null && maSinhVien.isNotEmpty)
          ? '?maSinhVien=${Uri.encodeComponent(maSinhVien)}'
          : '';
      final response = await http
          .get(Uri.parse('$_apiBase/phu-huynh/$parentId/dashboard$query'))
          .timeout(const Duration(seconds: 10));

      final body = _asMap(jsonDecode(response.body));
      if (response.statusCode == 200) {
        final children = _asMapList(body['children']);
        final active = _asMap(body['activeStudent']);
        final semesters = _asMapList(body['semesters']);
        final grades = _asMapList(body['grades']);
        final schedule = _asMapList(body['schedule']);
        final warnings = _asMapList(body['warnings']);
        final notices = _asMapList(body['notices']);

        if (!mounted) return;
        setState(() {
          _loadedParentId = parentId;
          _children = children;
          _activeStudent = active;
          _semesters = semesters;
          _grades = grades;
          _schedule = schedule;
          _warnings = warnings;
          _notices = notices;
          _selectedMssv = active['MaSinhVien']?.toString();
          _isLoading = false;
        });

        final semCodes = _collectSemesterCodes();
        String nextSem = _selectedSemester ?? '';
        if (nextSem.isEmpty || !semCodes.contains(nextSem)) {
          nextSem = semCodes.isNotEmpty ? semCodes.first.toString() : '';
        }
        if (!mounted) return;
        setState(() {
          _selectedSemester = nextSem.isEmpty ? null : nextSem;
        });
      } else {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _errorMessage =
              body['message']?.toString() ??
              'Không tải được dữ liệu phụ huynh.';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage =
            'Lỗi kết nối tới backend ($_apiBase). Hãy kiểm tra Node.js và SQL Server.';
      });
    }
  }

  int get _unreadWarningsCount {
    int count = 0;
    for (final w in _warnings) {
      final wm = _asMap(w);
      if (wm['DaDoc'] == false || wm['DaDoc'] == 0 || wm['DaDoc'] == null) {
        count += 1;
      }
    }
    return count;
  }

  int get _unreadNoticesCount {
    int count = 0;
    for (final n in _notices) {
      final nm = _asMap(n);
      if (nm['DaDoc'] == false || nm['DaDoc'] == 0 || nm['DaDoc'] == null) {
        count += 1;
      }
    }
    return count;
  }

  Future _openWarningsPage() async {
    final mssv = (_activeStudent['MaSinhVien'] ?? '').toString();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) {
          return _buildWarningsTarget();
        },
      ),
    );
    _fetchDashboard(maSinhVien: mssv);
  }

  Widget _buildWarningsTarget() {
    final dynamic page = ParentWarningsPage as dynamic;
    try {
      return page(
        userData: {
          'maNguoiDung': (AuthSession.instance.userCode ?? '').trim(),
          'maSinhVien': (_activeStudent['MaSinhVien'] ?? '').toString(),
          'hoTenSinhVien': (_activeStudent['HoTenSinhVien'] ?? '').toString(),
          'vaiTro': 'PHU_HUYNH',
        },
      );
    } catch (_) {
      return const ParentWarningsPage(userData: {});
    }
  }

  Future _openNoticesPage() async {
    final mssv = (_activeStudent['MaSinhVien'] ?? '').toString();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) {
          return const ParentNoticesPage();
        },
      ),
    );
    _fetchDashboard(maSinhVien: mssv);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Container(
        color: _bgDarkEmerald,
        child: const Center(
          child: CircularProgressIndicator(color: _accentMint),
        ),
      );
    }

    if (_errorMessage != null) {
      return Container(
        color: _bgDarkEmerald,
        padding: const EdgeInsets.all(16),
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: _cardEmerald,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _borderEmerald),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  color: _accentGold,
                  size: 36,
                ),
                const SizedBox(height: 10),
                Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: _textLight),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () {
                    _fetchDashboard(maSinhVien: _selectedMssv);
                  },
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
        ),
      );
    }

    final semCodeList = _collectSemesterCodes();

    final semSummary = _semesters.firstWhere(
      (s) => _asMap(s)['MaHocKy']?.toString() == _selectedSemester,
      orElse: () => _semesters.isNotEmpty ? _semesters.first : {},
    );
    final latestSummary = _semesters.isNotEmpty ? _semesters.first : {};

    final filteredSchedule = _schedule.where((item) {
      if (_selectedSemester == null) return true;
      return _asMap(item)['MaHocKy']?.toString() == _selectedSemester;
    }).toList();

    final filteredGrades = _grades.where((item) {
      if (_selectedSemester == null) return true;
      return _asMap(item)['MaHocKy']?.toString() == _selectedSemester;
    }).toList();

    return Container(
      color: _bgDarkEmerald,
      child: RefreshIndicator(
        color: _accentMint,
        backgroundColor: _cardEmerald,
        onRefresh: () {
          return _fetchDashboard(maSinhVien: _selectedMssv);
        },
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          children: [
            _buildActionButtons(),
            const SizedBox(height: 12),
            if (_children.length != 1) ...[
              _buildChildSwitcher(_children),
              const SizedBox(height: 12),
            ],
            _buildClassAndAdvisorCard(),
            const SizedBox(height: 12),
            if (semCodeList.isNotEmpty) ...[
              _buildSemesterBar(semCodeList),
              const SizedBox(height: 12),
            ],
            _buildKpiSection(_asMap(latestSummary), _asMap(semSummary)),
            const SizedBox(height: 12),
            _buildScheduleSection(filteredSchedule),
            const SizedBox(height: 12),
            _buildGradesSection(filteredGrades),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButtons() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = !(constraints.maxWidth < 600);
        final unreadWarn = _unreadWarningsCount;
        final unreadNotice = _unreadNoticesCount;

        final warningBtn = _BigActionTile(
          title: 'Cảnh báo sinh viên',
          subtitle: unreadWarn != 0
              ? 'Có $unreadWarn cảnh báo rớt/nợ/nghỉ cần xem'
              : 'Tổng cộng ${_warnings.length} cảnh báo học tập',
          icon: Icons.warning_amber_rounded,
          bgColor: const Color(0xFF4A1820),
          borderColor: const Color(0xFFF87171),
          iconColor: const Color(0xFFFCA5A5),
          badgeCount: unreadWarn,
          onTap: _openWarningsPage,
        );

        final noticeBtn = _BigActionTile(
          title: 'Thông báo nhà trường',
          subtitle: unreadNotice != 0
              ? 'Có $unreadNotice thông báo chưa đọc'
              : 'Tổng cộng ${_notices.length} thông báo chính thức',
          icon: Icons.campaign_rounded,
          bgColor: _cardEmerald,
          borderColor: _accentMint,
          iconColor: _accentMint,
          badgeCount: unreadNotice,
          onTap: _openNoticesPage,
        );

        if (isWide) {
          return Row(
            children: [
              Expanded(child: warningBtn),
              const SizedBox(width: 12),
              Expanded(child: noticeBtn),
            ],
          );
        }
        return Column(
          children: [warningBtn, const SizedBox(height: 10), noticeBtn],
        );
      },
    );
  }

  Widget _buildChildSwitcher(List childrenList) {
    final items = [];
    for (final rawC in childrenList) {
      final c = _asMap(rawC);
      items.add(
        DropdownMenuItem(
          value: c['MaSinhVien'].toString(),
          child: Text(
            '${c['HoTenSinhVien']} (${c['MaSinhVien']})',
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _cardEmerald,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderEmerald),
      ),
      child: Row(
        children: [
          const Icon(Icons.family_restroom_rounded, color: _accentMint),
          const SizedBox(width: 8),
          const Text(
            'Sinh viên:',
            style: TextStyle(color: _textLight, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton(
                value: _selectedMssv,
                isExpanded: true,
                dropdownColor: _cardElevated,
                style: const TextStyle(
                  color: _textLight,
                  fontWeight: FontWeight.w600,
                ),
                items: List.from(items),
                onChanged: (val) {
                  if (val != null && val.toString() != _selectedMssv) {
                    _fetchDashboard(maSinhVien: val.toString());
                  }
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClassAndAdvisorCard() {
    final isWarning =
        (_activeStudent['TrangThaiHocTap'] ?? '').toString() == 'CanhBaoHocTap';

    final rows = [
      {
        'label': 'Sinh viên / MSSV',
        'value':
            '${_activeStudent['HoTenSinhVien'] ?? '-'} (${_activeStudent['MaSinhVien'] ?? '-'})',
      },
      {
        'label': 'Lớp hành chính',
        'value':
            '${_activeStudent['TenLopHanhChinh'] ?? '-'} (${_activeStudent['MaLopHanhChinh'] ?? '-'})',
      },
      {
        'label': 'Ngành & Khoa',
        'value':
            '${_activeStudent['TenNganh'] ?? '-'} - ${_activeStudent['TenKhoa'] ?? '-'}',
      },
      {
        'label': 'Cố vấn học tập (CVHT)',
        'value': '${_activeStudent['TenCoVanHocTap'] ?? 'Chưa phân công'}',
      },
      {
        'label': 'Điện thoại CVHT',
        'value': '${_activeStudent['SdtCoVanHocTap'] ?? 'Chưa cập nhật'}',
      },
      {
        'label': 'Email CVHT',
        'value': '${_activeStudent['EmailCoVanHocTap'] ?? 'Chưa cập nhật'}',
      },
    ];

    final rowWidgets = [];
    for (int i = 0; i < rows.length; i += 1) {
      if (i != 0) {
        rowWidgets.add(const Divider(color: _borderEmerald, height: 14));
      }
      rowWidgets.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 118,
              child: Text(
                rows[i]['label'] ?? '',
                style: const TextStyle(color: _textMuted, fontSize: 12.5),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                rows[i]['value'] ?? '',
                style: const TextStyle(
                  color: _textLight,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      );
    }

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
              const Icon(Icons.school_rounded, color: _accentMint, size: 21),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'THÔNG TIN LỚP HỌC & CVHT',
                  style: TextStyle(
                    color: _textLight,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isWarning ? const Color(0xFF5A1C24) : _cardElevated,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isWarning ? 'Cảnh báo' : 'Đang học',
                  style: TextStyle(
                    color: isWarning ? const Color(0xFFFCA5A5) : _accentMint,
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...List.from(rowWidgets),
        ],
      ),
    );
  }

  Widget _buildSemesterBar(List semCodeList) {
    final value = semCodeList.contains(_selectedSemester)
        ? _selectedSemester
        : semCodeList.first.toString();

    final items = [];
    for (final code in semCodeList) {
      items.add(
        DropdownMenuItem(value: code.toString(), child: Text('HK $code')),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _cardEmerald,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderEmerald),
      ),
      child: Row(
        children: [
          const Icon(Icons.filter_list_rounded, color: _accentMint, size: 20),
          const SizedBox(width: 8),
          const Text(
            'Học kỳ:',
            style: TextStyle(color: _textLight, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: _cardElevated,
              borderRadius: BorderRadius.circular(10),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton(
                value: value,
                dropdownColor: _cardElevated,
                style: const TextStyle(
                  color: _textLight,
                  fontWeight: FontWeight.w600,
                ),
                iconEnabledColor: _accentMint,
                items: List.from(items),
                onChanged: (val) {
                  setState(() {
                    _selectedSemester = val?.toString();
                  });
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiSection(Map latestSummary, Map semSummary) {
    final cpa = latestSummary['DiemCPA'] ?? semSummary['DiemCPA'] ?? 0;
    final gpa = semSummary['DiemGPA'] ?? 0;
    final tcNoRaw = semSummary['SoTinChiNo'] ?? 0;
    final tcNoNum = num.tryParse(tcNoRaw.toString()) ?? 0;
    final xepLoai =
        (semSummary['XepLoaiHocLuc'] ?? latestSummary['XepLoaiHocLuc'] ?? '-')
            .toString();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardEmerald,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderEmerald),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 12,
        children: [
          _KpiItem(title: 'CPA tích lũy', value: '$cpa', color: _accentMint),
          _KpiItem(title: 'GPA kỳ', value: '$gpa', color: _accentGold),
          _KpiItem(
            title: 'Tín chỉ nợ',
            value: '$tcNoRaw TC',
            color: tcNoNum != 0 ? const Color(0xFFFCA5A5) : _textLight,
          ),
          _KpiItem(title: 'Xếp loại', value: xepLoai, color: _accentMint),
        ],
      ),
    );
  }

  Widget _buildScheduleSection(List items) {
    final bodyWidgets = [];
    if (items.isEmpty) {
      bodyWidgets.add(
        const Text(
          'Không có lịch học phần trong học kỳ này.',
          style: TextStyle(color: _textMuted),
        ),
      );
    } else {
      for (int i = 0; i < items.length; i += 1) {
        if (i != 0) {
          bodyWidgets.add(const Divider(color: _borderEmerald, height: 16));
        }
        final item = _asMap(items[i]);
        bodyWidgets.add(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      '${item['MaMonHoc']} - ${item['TenMonHoc']}',
                      style: const TextStyle(
                        color: _textLight,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${item['SoTinChi'] ?? 0} TC',
                    style: const TextStyle(
                      color: _accentMint,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Lịch: ${item['LichHoc'] ?? '-'}  •  Phòng: ${item['PhongHoc'] ?? '-'} (${item['TenNhom'] ?? ''})',
                style: const TextStyle(color: _accentGold, fontSize: 12.5),
              ),
              const SizedBox(height: 2),
              Text(
                'GV: ${item['TenGiangVien'] ?? 'Chưa phân công'}',
                style: const TextStyle(color: _textMuted, fontSize: 12),
              ),
            ],
          ),
        );
      }
    }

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
              const Icon(
                Icons.calendar_month_rounded,
                color: _accentMint,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'THỜI KHÓA BIỂU CỦA CON (HK ${_selectedSemester ?? '-'})',
                  style: const TextStyle(
                    color: _textLight,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...List.from(bodyWidgets),
        ],
      ),
    );
  }

  Widget _buildGradesSection(List grades) {
    final rows = [];
    for (final rawG in grades) {
      final g = _asMap(rawG);
      final isFailed = g['TrangThaiMon'] == 'RotMon';
      rows.add(
        DataRow(
          cells: [
            DataCell(
              Text(
                '${g['MaMonHoc'] ?? ''} - ${g['TenMonHoc'] ?? '-'}',
                style: const TextStyle(
                  color: _textLight,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            DataCell(
              Text(
                '${g['SoTinChi'] ?? '-'}',
                style: const TextStyle(color: _textMuted),
              ),
            ),
            DataCell(
              Text(
                '${g['DiemGiuaKy'] ?? '-'}',
                style: const TextStyle(color: _textLight),
              ),
            ),
            DataCell(
              Text(
                '${g['DiemCuoiKy'] ?? '-'}',
                style: const TextStyle(color: _textLight),
              ),
            ),
            DataCell(
              Text(
                '${g['DiemTongKet'] ?? '-'}',
                style: TextStyle(
                  color: isFailed ? const Color(0xFFFCA5A5) : _accentMint,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            DataCell(
              Text(
                '${g['DiemChu'] ?? '-'}',
                style: const TextStyle(
                  color: _accentGold,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            DataCell(
              Text(
                _formatStatus((g['TrangThaiMon'] ?? 'DangHoc').toString()),
                style: TextStyle(
                  color: isFailed ? const Color(0xFFFCA5A5) : _accentMint,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    }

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
              const Icon(Icons.grade_rounded, color: _accentMint, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'BẢNG ĐIỂM CỦA CON (HK ${_selectedSemester ?? '-'})',
                  style: const TextStyle(
                    color: _textLight,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (grades.isEmpty)
            const Text(
              'Chưa có dữ liệu điểm trong học kỳ này.',
              style: TextStyle(color: _textMuted),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 14,
                horizontalMargin: 8,
                headingRowColor: WidgetStateProperty.all(_cardElevated),
                border: TableBorder.symmetric(
                  inside: const BorderSide(color: _borderEmerald, width: 0.6),
                ),
                columns: const [
                  DataColumn(
                    label: Text(
                      'Môn học',
                      style: TextStyle(
                        color: _textLight,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'TC',
                      style: TextStyle(
                        color: _textLight,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'GK',
                      style: TextStyle(
                        color: _textLight,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'CK',
                      style: TextStyle(
                        color: _textLight,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'TK',
                      style: TextStyle(
                        color: _textLight,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'Chữ',
                      style: TextStyle(
                        color: _textLight,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'Trạng thái',
                      style: TextStyle(
                        color: _textLight,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
                rows: List.from(rows),
              ),
            ),
        ],
      ),
    );
  }

  String _formatStatus(String raw) {
    switch (raw) {
      case 'Dat':
        return 'Đạt';
      case 'RotMon':
        return 'Rớt môn';
      case 'MienGiam':
        return 'Miễn giảm';
      default:
        return 'Đang học';
    }
  }
}

class _BigActionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color bgColor;
  final Color borderColor;
  final Color iconColor;
  final int badgeCount;
  final VoidCallback onTap;

  const _BigActionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.bgColor,
    required this.borderColor,
    required this.iconColor,
    required this.badgeCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor, width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.black26,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(color: iconColor, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              if (badgeCount != 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: const TextStyle(
                      color: Color(0xFF0E3B2C),
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, color: iconColor),
            ],
          ),
        ),
      ),
    );
  }
}

class _KpiItem extends StatelessWidget {
  final String title;
  final String value;
  final Color color;

  const _KpiItem({
    required this.title,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 130,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: _ParentHomePageState._textMuted,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}
