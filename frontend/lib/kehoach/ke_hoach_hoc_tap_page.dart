import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';
import '../layout/layout.dart';
import '../services/socket_service.dart';

enum _LoaiKeHoach {
  baoCao('Nộp bài báo cáo'),
  thiKy('Thời gian thi học kỳ'),
  lichHocTkb('Lịch học (TKB)');

  final String label;
  const _LoaiKeHoach(this.label);
}

class _MucKeHoachItem {
  final String id;
  final _LoaiKeHoach loai;
  final String maMonHoc;
  final String tenMonHoc;
  final String? maLopHocPhan;
  final String? maHocKy;
  final String tieuDe;
  final String? ghiChu;
  final DateTime thoiGianNhac;
  DateTime? lanThongBaoCuoi;
  bool daThongBao;
  bool daCanhBaoQuaHan;
  bool daHoanThanh;

  _MucKeHoachItem({
    required this.id,
    required this.loai,
    required this.maMonHoc,
    required this.tenMonHoc,
    this.maLopHocPhan,
    this.maHocKy,
    required this.tieuDe,
    this.ghiChu,
    required this.thoiGianNhac,
    this.lanThongBaoCuoi,
    this.daThongBao = false,
    this.daCanhBaoQuaHan = false,
    this.daHoanThanh = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'loai': loai.name,
    'maMonHoc': maMonHoc,
    'tenMonHoc': tenMonHoc,
    'maLopHocPhan': maLopHocPhan,
    'maHocKy': maHocKy,
    'tieuDe': tieuDe,
    'ghiChu': ghiChu,
    'thoiGianNhac': thoiGianNhac.toIso8601String(),
    'lanThongBaoCuoi': lanThongBaoCuoi?.toIso8601String(),
    'daThongBao': daThongBao,
    'daCanhBaoQuaHan': daCanhBaoQuaHan,
    'daHoanThanh': daHoanThanh,
  };

  factory _MucKeHoachItem.fromJson(Map<String, dynamic> json) {
    final loaiStr = json['loai']?.toString() ?? 'baoCao';
    final loai = _LoaiKeHoach.values.firstWhere(
      (e) => e.name == loaiStr,
      orElse: () => _LoaiKeHoach.baoCao,
    );
    final rawLast = json['lanThongBaoCuoi']?.toString();
    final parsedLast = (rawLast != null && rawLast.isNotEmpty)
        ? DateTime.tryParse(rawLast)
        : null;
    final daThongBao = json['daThongBao'] == true;

    return _MucKeHoachItem(
      id: json['id']?.toString() ?? UniqueKey().toString(),
      loai: loai,
      maMonHoc: json['maMonHoc']?.toString() ?? '',
      tenMonHoc: json['tenMonHoc']?.toString() ?? '',
      maLopHocPhan: json['maLopHocPhan']?.toString(),
      maHocKy: json['maHocKy']?.toString(),
      tieuDe: json['tieuDe']?.toString() ?? '',
      ghiChu: json['ghiChu']?.toString(),
      thoiGianNhac:
          DateTime.tryParse(json['thoiGianNhac']?.toString() ?? '') ??
          DateTime.now(),
      lanThongBaoCuoi:
          parsedLast ??
          (daThongBao
              ? DateTime.tryParse(json['thoiGianNhac']?.toString() ?? '')
              : null),
      daThongBao: daThongBao,
      daCanhBaoQuaHan: json['daCanhBaoQuaHan'] == true,
      daHoanThanh: json['daHoanThanh'] == true,
    );
  }
}

class KeHoachHocTapPage extends StatefulWidget {
  const KeHoachHocTapPage({super.key});

  @override
  State<KeHoachHocTapPage> createState() => _KeHoachHocTapPageState();
}

class _KeHoachHocTapPageState extends State<KeHoachHocTapPage> {
  static const String _baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://dacn-onwe.onrender.com',
  );

  final _formKey = GlobalKey<FormState>();
  final _tieuDeController = TextEditingController();
  final _ghiChuController = TextEditingController();

  _LoaiKeHoach _loaiChon = _LoaiKeHoach.baoCao;
  String? _selectedMonKey;
  DateTime _ngayChon = DateTime.now();
  TimeOfDay _gioChon = const TimeOfDay(hour: 8, minute: 0);

  bool _loading = false;
  String? _errorMsg;
  DateTime _now = DateTime.now();

  List _monChuaHoacDangHoc = [];
  List _lichHocTkb = [];
  List<_MucKeHoachItem> _danhSachKeHoach = [];
  Timer? _reminderTimer;
  StreamSubscription? _socketSub;
  OverlayEntry? _activeTopBanner;

  @override
  void initState() {
    super.initState();
    _loadData();

    SocketService.instance.connect(AuthSession.instance.userCode);
    _socketSub = SocketService.instance.onReminder.listen((payload) {
      if (!mounted) return;
      final tieuDe = payload['tieuDe']?.toString() ?? 'Nhắc hẹn kế hoạch';
      final noiDung = payload['noiDung']?.toString() ?? '';
      final isOverdue =
          payload['quaHan'] == true || tieuDe.toLowerCase().contains('quá hạn');
      _hienThongBaoPhiaTren(
        tieuDe: tieuDe,
        noiDung: noiDung,
        isOverdue: isOverdue,
      );
    });

    _reminderTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _kiemTraVaGuiThongBaoDenHan(),
    );
  }

  @override
  void dispose() {
    _removeTopBanner();
    _socketSub?.cancel();
    _reminderTimer?.cancel();
    _tieuDeController.dispose();
    _ghiChuController.dispose();
    super.dispose();
  }

  void _removeTopBanner() {
    _activeTopBanner?.remove();
    _activeTopBanner = null;
  }

  void _hienThongBaoPhiaTren({
    required String tieuDe,
    required String noiDung,
    bool isOverdue = false,
    bool isSuccess = false,
  }) {
    if (!mounted) return;
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;

    _removeTopBanner();

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => _TopNotificationBanner(
        tieuDe: tieuDe,
        noiDung: noiDung,
        isOverdue: isOverdue,
        isSuccess: isSuccess,
        onDismiss: () {
          if (_activeTopBanner == entry) {
            _removeTopBanner();
          } else {
            entry.remove();
          }
        },
      ),
    );

    _activeTopBanner = entry;
    overlay.insert(entry);
  }

  Map<String, String> _headers() {
    final session = AuthSession.instance;
    final h = <String, String>{'Content-Type': 'application/json'};
    if (session.token != null && session.token!.isNotEmpty) {
      h['Authorization'] = 'Bearer ${session.token}';
    }
    if (session.userCode != null && session.userCode!.isNotEmpty) {
      h['x-user-code'] = session.userCode!;
    }
    return h;
  }

  String _formatDateTime(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/$y $hh:$mm';
  }

  bool _daQuaHan(_MucKeHoachItem item, DateTime now) {
    return !item.daHoanThanh && now.isAfter(item.thoiGianNhac);
  }

  Duration? _chuKyNhacChoMuc(_MucKeHoachItem item, DateTime now) {
    if (item.daHoanThanh) return null;
    final conLai = item.thoiGianNhac.difference(now);
    if (conLai.isNegative) {
      return null;
    }
    if (conLai <= const Duration(hours: 1)) {
      return const Duration(minutes: 5);
    }
    if (conLai <= const Duration(days: 1)) {
      return const Duration(minutes: 30);
    }
    return const Duration(days: 3);
  }

  String _moTaTanSuatNhac(_MucKeHoachItem item, DateTime now) {
    if (item.daHoanThanh) return 'Đã hoàn thành (ngừng nhắc)';
    if (_daQuaHan(item, now)) {
      return item.daCanhBaoQuaHan
          ? 'Đã quá hạn (đã lưu cảnh báo 1 lần, ngừng nhắc)'
          : 'Đã quá hạn (sẽ cảnh báo 1 lần)';
    }
    final chuKy = _chuKyNhacChoMuc(item, now);
    if (chuKy == const Duration(minutes: 5)) {
      return 'Trong 1h tới: nhắc mỗi 5 phút';
    }
    if (chuKy == const Duration(minutes: 30)) {
      return 'Trong 24h tới: nhắc mỗi 30 phút';
    }
    return 'Còn xa: nhắc mỗi 3 ngày';
  }

  bool _canNhacNgayBayGio(_MucKeHoachItem item, DateTime now) {
    if (item.daHoanThanh) return false;

    if (_daQuaHan(item, now)) {
      return !item.daCanhBaoQuaHan;
    }

    final chuKy = _chuKyNhacChoMuc(item, now);
    if (chuKy == null) return false;

    if (item.lanThongBaoCuoi == null) {
      final conLai = item.thoiGianNhac.difference(now);
      return conLai <= const Duration(days: 1);
    }
    return now.difference(item.lanThongBaoCuoi!) >= chuKy;
  }

  Future<void> _loadData() async {
    final session = AuthSession.instance;
    if (!session.isStudent || (session.userCode ?? '').isEmpty) return;

    setState(() {
      _loading = true;
      _errorMsg = null;
    });

    try {
      final userCode = Uri.encodeQueryComponent(session.userCode!);
      final tkbFuture = http.get(
        Uri.parse('$_baseUrl/api/thoi-khoa-bieu?userCode=$userCode'),
        headers: _headers(),
      );
      final khFuture = http.get(
        Uri.parse('$_baseUrl/api/ke-hoach-hoc-tap?userCode=$userCode'),
        headers: _headers(),
      );

      final responses = await Future.wait([tkbFuture, khFuture]);
      final Map<String, Map<String, dynamic>> monMap = {};

      if (responses[0].statusCode == 200) {
        final tkbJson = jsonDecode(responses[0].body);
        if (tkbJson is Map<String, dynamic> && tkbJson['success'] == true) {
          final list = (tkbJson['data'] as List? ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _lichHocTkb = list;

          for (final item in list) {
            final maMon = item['MaMonHoc']?.toString() ?? '';
            final diemTk = item['DiemTongKet'];
            if (maMon.isNotEmpty && diemTk == null) {
              final k = 'TKB|$maMon|${item['MaLopHocPhan'] ?? ''}';
              monMap[k] = {
                'key': k,
                'maMonHoc': maMon,
                'tenMonHoc': item['TenMonHoc']?.toString() ?? maMon,
                'maLopHocPhan': item['MaLopHocPhan']?.toString(),
                'maHocKy': item['MaHocKy']?.toString(),
                'trangThai': 'Đang học theo TKB (chưa có điểm)',
              };
            }
          }
        }
      }

      if (responses[1].statusCode == 200) {
        final khJson = jsonDecode(responses[1].body);
        if (khJson is Map<String, dynamic> && khJson['success'] == true) {
          final rawItems = (khJson['data'] as List? ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .map(_MucKeHoachItem.fromJson)
              .toList();
          _danhSachKeHoach = rawItems;

          final rawMonHoc = khJson['monHoc'];
          if (rawMonHoc is List && rawMonHoc.isNotEmpty) {
            monMap.clear();
            for (final m in rawMonHoc) {
              if (m is Map) {
                final map = Map<String, dynamic>.from(m);
                final k =
                    map['key']?.toString() ??
                    '${map['maMonHoc']}_${map['maLopHocPhan'] ?? 'KH'}';
                map['key'] = k;
                monMap[k] = map;
              }
            }
          }
        }
      }

      _monChuaHoacDangHoc = monMap.values.toList();
      if (_monChuaHoacDangHoc.isNotEmpty) {
        final stillExists = _monChuaHoacDangHoc.any(
          (m) => m['key']?.toString() == _selectedMonKey,
        );
        if (!stillExists) {
          _selectedMonKey = _monChuaHoacDangHoc.first['key']?.toString();
        }
      } else {
        _selectedMonKey = null;
      }

      await _kiemTraVaGuiThongBaoDenHan();
    } catch (e) {
      _errorMsg = 'Không tải được dữ liệu kế hoạch: $e';
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _now = DateTime.now();
        });
      }
    }
  }

  Future<void> _luuKeHoachLenServer() async {
    final session = AuthSession.instance;
    if (!session.isStudent || (session.userCode ?? '').isEmpty) return;

    try {
      await http.put(
        Uri.parse('$_baseUrl/api/ke-hoach-hoc-tap'),
        headers: _headers(),
        body: jsonEncode({
          'userCode': session.userCode,
          'items': _danhSachKeHoach.map((e) => e.toJson()).toList(),
        }),
      );
    } catch (_) {}
  }

  Future<void> _guiCanhBaoQuaHanLenDb(_MucKeHoachItem item) async {
    final session = AuthSession.instance;
    if ((session.userCode ?? '').isEmpty) return;

    try {
      await http.post(
        Uri.parse('$_baseUrl/api/ke-hoach-hoc-tap/nhac-hen'),
        headers: _headers(),
        body: jsonEncode({
          'userCode': session.userCode,
          'luuDb': true,
          'tieuDe':
              'Bài của bạn đã quá hạn: [${item.loai.label}] ${item.tenMonHoc} - ${item.tieuDe}',
          'noiDung':
              'Mốc thời gian ${_formatDateTime(item.thoiGianNhac)} môn ${item.tenMonHoc} (${item.maMonHoc}) đã quá hạn. ${item.ghiChu ?? ''}',
          'maLopHocPhan': item.maLopHocPhan,
        }),
      );
    } catch (_) {}
  }

  Future<void> _kiemTraVaGuiThongBaoDenHan() async {
    if (!mounted) return;
    final now = DateTime.now();

    if (_danhSachKeHoach.isEmpty) {
      setState(() => _now = now);
      return;
    }

    final dueItems = _danhSachKeHoach
        .where((m) => _canNhacNgayBayGio(m, now))
        .toList();

    if (dueItems.isEmpty) {
      setState(() => _now = now);
      return;
    }

    bool coMucQuaHanMoi = false;
    setState(() {
      _now = now;
      for (final item in dueItems) {
        final quaHan = _daQuaHan(item, now);
        item.lanThongBaoCuoi = now;
        item.daThongBao = true;
        if (quaHan) {
          item.daCanhBaoQuaHan = true;
          coMucQuaHanMoi = true;
        }
      }
    });

    for (final item in dueItems) {
      final quaHan = _daQuaHan(item, now);
      if (quaHan) {
        await _guiCanhBaoQuaHanLenDb(item);
        if (!mounted) return;
        _hienThongBaoPhiaTren(
          tieuDe: 'Bài của bạn đã quá hạn',
          noiDung:
              '[${item.loai.label}] ${item.tenMonHoc} — ${item.tieuDe} (${_formatDateTime(item.thoiGianNhac)})',
          isOverdue: true,
        );
      } else {
        _hienThongBaoPhiaTren(
          tieuDe: 'Nhắc lịch ${item.loai.label.toLowerCase()}',
          noiDung:
              '${item.tenMonHoc}: ${item.tieuDe} • Hạn ${_formatDateTime(item.thoiGianNhac)}',
          isOverdue: false,
        );
      }
    }

    if (coMucQuaHanMoi) {
      await _luuKeHoachLenServer();
    }
  }

  Future<void> _chonNgay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _ngayChon,
      firstDate: DateTime(DateTime.now().year - 1),
      lastDate: DateTime(DateTime.now().year + 3),
    );
    if (picked != null) {
      setState(() => _ngayChon = picked);
    }
  }

  Future<void> _chonGio() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _gioChon,
    );
    if (picked != null) {
      setState(() => _gioChon = picked);
    }
  }

  Future<void> _themKeHoach() async {
    if (!_formKey.currentState!.validate()) return;
    if (_monChuaHoacDangHoc.isEmpty) return;

    Map<String, dynamic> mon = _monChuaHoacDangHoc.first;
    for (final m in _monChuaHoacDangHoc) {
      if (m['key']?.toString() == _selectedMonKey) {
        mon = m;
        break;
      }
    }

    final thoiGian = DateTime(
      _ngayChon.year,
      _ngayChon.month,
      _ngayChon.day,
      _gioChon.hour,
      _gioChon.minute,
    );

    final newItem = _MucKeHoachItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      loai: _loaiChon,
      maMonHoc: mon['maMonHoc']?.toString() ?? '',
      tenMonHoc: mon['tenMonHoc']?.toString() ?? '',
      maLopHocPhan: mon['maLopHocPhan']?.toString(),
      maHocKy: mon['maHocKy']?.toString(),
      tieuDe: _tieuDeController.text.trim(),
      ghiChu: _ghiChuController.text.trim().isEmpty
          ? null
          : _ghiChuController.text.trim(),
      thoiGianNhac: thoiGian,
    );

    setState(() {
      _danhSachKeHoach.insert(0, newItem);
      _tieuDeController.clear();
      _ghiChuController.clear();
    });

    await _luuKeHoachLenServer();
    _hienThongBaoPhiaTren(
      tieuDe: 'Đã thêm vào kế hoạch học tập',
      noiDung:
          '${newItem.tenMonHoc}: ${newItem.tieuDe} (${_formatDateTime(newItem.thoiGianNhac)})',
      isSuccess: true,
    );
    await _kiemTraVaGuiThongBaoDenHan();
  }

  DateTime _nextDateForWeekday(String? thuTrongTuan, int? tietBatDau) {
    final now = DateTime.now();
    final mapThu = <String, int>{
      'thứ 2': DateTime.monday,
      'thu 2': DateTime.monday,
      'thứ 3': DateTime.tuesday,
      'thu 3': DateTime.tuesday,
      'thứ 4': DateTime.wednesday,
      'thu 4': DateTime.wednesday,
      'thứ 5': DateTime.thursday,
      'thu 5': DateTime.thursday,
      'thứ 6': DateTime.friday,
      'thu 6': DateTime.friday,
      'thứ 7': DateTime.saturday,
      'thu 7': DateTime.saturday,
      'chủ nhật': DateTime.sunday,
      'chu nhat': DateTime.sunday,
    };

    final key = (thuTrongTuan ?? '').trim().toLowerCase();
    final targetWeekday = mapThu[key] ?? now.weekday;
    int delta = (targetWeekday - now.weekday) % 7;
    if (delta == 0) delta = 7;

    final startHour = tietBatDau != null ? (6 + tietBatDau).clamp(6, 20) : 7;
    return DateTime(now.year, now.month, now.day + delta, startHour, 0);
  }

  Future<void> _duaTkbVaoKeHoach(Map<String, dynamic> tkb) async {
    final maMon = tkb['MaMonHoc']?.toString() ?? '';
    final tenMon = tkb['TenMonHoc']?.toString() ?? maMon;
    final maLhp = tkb['MaLopHocPhan']?.toString();
    final maHocKy = tkb['MaHocKy']?.toString();
    final lichHoc = tkb['LichHoc']?.toString() ?? '';
    final phong = tkb['PhongHoc']?.toString() ?? '';
    final tietBatDau = int.tryParse(tkb['TietBatDau']?.toString() ?? '');
    final thoiGian = _nextDateForWeekday(
      tkb['ThuTrongTuan']?.toString(),
      tietBatDau,
    );

    final item = _MucKeHoachItem(
      id: '${DateTime.now().microsecondsSinceEpoch}_$maMon',
      loai: _LoaiKeHoach.lichHocTkb,
      maMonHoc: maMon,
      tenMonHoc: tenMon,
      maLopHocPhan: maLhp,
      maHocKy: maHocKy,
      tieuDe: lichHoc.isNotEmpty ? lichHoc : 'Buổi học TKB',
      ghiChu: phong.isNotEmpty ? 'Phòng: $phong' : null,
      thoiGianNhac: thoiGian,
    );

    setState(() => _danhSachKeHoach.insert(0, item));
    await _luuKeHoachLenServer();

    if (!mounted) return;
    _hienThongBaoPhiaTren(
      tieuDe: 'Đã đưa lịch học vào kế hoạch',
      noiDung: '$tenMon • ${item.tieuDe} (${_formatDateTime(thoiGian)})',
      isSuccess: true,
    );
  }

  Widget _buildBody(BuildContext context, AuthSession session) {
    final colors = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tạo kế hoạch học tập',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Sinh viên: ${session.fullName ?? ''} (${session.userCode ?? ''})',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: colors.onSurface.withValues(alpha: 0.78),
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<_LoaiKeHoach>(
                      isExpanded: true,
                      initialValue: _loaiChon,
                      decoration: const InputDecoration(
                        labelText: 'Loại mốc kế hoạch',
                        border: OutlineInputBorder(),
                      ),
                      items: _LoaiKeHoach.values
                          .map(
                            (e) => DropdownMenuItem(
                              value: e,
                              child: Text(
                                e.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _loaiChon = v);
                      },
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      key: ValueKey(
                        'mon_${_monChuaHoacDangHoc.length}_$_selectedMonKey',
                      ),
                      initialValue:
                          _monChuaHoacDangHoc.any(
                            (m) => m['key']?.toString() == _selectedMonKey,
                          )
                          ? _selectedMonKey
                          : null,
                      decoration: InputDecoration(
                        labelText: 'Môn chưa học / đang học chưa có điểm',
                        hintText: _monChuaHoacDangHoc.isEmpty
                            ? 'Không tìm thấy môn chưa học hoặc chưa có điểm'
                            : 'Chọn môn học',
                        border: const OutlineInputBorder(),
                      ),
                      items: _monChuaHoacDangHoc.map((m) {
                        final key = m['key']?.toString() ?? '';
                        final maMon = m['maMonHoc']?.toString() ?? '';
                        final tenMon = m['tenMonHoc']?.toString() ?? '';
                        final trangThai = m['trangThai']?.toString() ?? '';
                        return DropdownMenuItem<String>(
                          value: key,
                          child: Text(
                            '$maMon - $tenMon ($trangThai)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: _monChuaHoacDangHoc.isEmpty
                          ? null
                          : (v) => setState(() => _selectedMonKey = v),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _chonNgay,
                            icon: const Icon(
                              Icons.calendar_today_rounded,
                              size: 18,
                            ),
                            label: Text(
                              'Ngày: ${_ngayChon.day.toString().padLeft(2, '0')}/${_ngayChon.month.toString().padLeft(2, '0')}/${_ngayChon.year}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _chonGio,
                            icon: const Icon(
                              Icons.access_time_rounded,
                              size: 18,
                            ),
                            label: Text(
                              'Giờ: ${_gioChon.hour.toString().padLeft(2, '0')}:${_gioChon.minute.toString().padLeft(2, '0')}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _tieuDeController,
                      decoration: InputDecoration(
                        labelText: _loaiChon == _LoaiKeHoach.thiKy
                            ? 'Tên kỳ thi / ca thi *'
                            : 'Nội dung nộp báo cáo / mốc kế hoạch *',
                        border: const OutlineInputBorder(),
                      ),
                      validator: (v) => (v ?? '').trim().isEmpty
                          ? 'Vui lòng nhập nội dung mốc kế hoạch'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _ghiChuController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Ghi chú (tùy chọn)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _monChuaHoacDangHoc.isEmpty
                                ? null
                                : _themKeHoach,
                            icon: const Icon(Icons.add_task_rounded),
                            label: const Text('Thêm vào kế hoạch'),
                          ),
                        ),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _kiemTraVaGuiThongBaoDenHan,
                            icon: const Icon(
                              Icons.notifications_active_outlined,
                            ),
                            label: const Text('Kiểm tra thông báo đến hạn'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Lịch học (TKB) có thể đưa vào kế hoạch',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_lichHocTkb.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Chưa có dữ liệu lịch học (TKB).'),
              ),
            )
          else
            ..._lichHocTkb.map((tkb) {
              final tenMon = tkb['TenMonHoc']?.toString() ?? '';
              final maMon = tkb['MaMonHoc']?.toString() ?? '';
              final lichHoc = tkb['LichHoc']?.toString() ?? '';
              final phong = tkb['PhongHoc']?.toString() ?? '';
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$maMon - $tenMon',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${lichHoc.isNotEmpty ? lichHoc : 'Chưa rõ lịch'} • Phòng: ${phong.isNotEmpty ? phong : '-'}',
                        style: const TextStyle(fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.tonalIcon(
                          onPressed: () => _duaTkbVaoKeHoach(tkb),
                          icon: const Icon(
                            Icons.playlist_add_rounded,
                            size: 18,
                          ),
                          label: const Text('Đưa vào KH'),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          const SizedBox(height: 20),
          Text(
            'Danh sách kế hoạch đã tạo',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          if (_errorMsg != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(_errorMsg!, style: TextStyle(color: colors.error)),
            ),
          if (_danhSachKeHoach.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Chưa có mục nào trong kế hoạch học tập.'),
              ),
            )
          else
            ..._danhSachKeHoach.map((item) {
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  leading: Checkbox(
                    value: item.daHoanThanh,
                    onChanged: (val) async {
                      setState(() => item.daHoanThanh = val ?? false);
                      await _luuKeHoachLenServer();
                    },
                  ),
                  title: Text(
                    '[${item.loai.label}] ${item.tenMonHoc} - ${item.tieuDe}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      decoration: item.daHoanThanh
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Thời gian: ${_formatDateTime(item.thoiGianNhac)}'
                      '${item.ghiChu != null ? ' • ${item.ghiChu}' : ''}'
                      ' • ${_moTaTanSuatNhac(item, _now)}',
                    ),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () async {
                      setState(() {
                        _danhSachKeHoach.removeWhere((e) => e.id == item.id);
                      });
                      await _luuKeHoachLenServer();
                    },
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = AuthSession.instance;

    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        return AppLayout(
          title: 'Kế hoạch học tập',
          currentIndex: 6,
          onNavTap: (index) {
            if (!session.isStudent) {
              if (index == 0) {
                Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
              }
              if (index == 1) Navigator.pushNamed(context, '/tra-cuu-nganh');
              return;
            }
            switch (index) {
              case 0:
                Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
                break;
              case 1:
                Navigator.pushNamed(context, '/tra-cuu-nganh');
                break;
              case 2:
                Navigator.pushNamed(context, '/mo-phong');
                break;
              case 3:
                Navigator.pushNamed(context, '/thoi-khoa-bieu');
                break;
              case 4:
                Navigator.pushNamed(context, '/canh-bao-hoc-phan');
                break;
              case 5:
                Navigator.pushNamed(context, '/don-nghi-hoc');
                break;
              case 6:
                break;
            }
          },
          body: !session.isStudent
              ? Center(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Vui lòng đăng nhập bằng tài khoản sinh viên để tạo kế hoạch học tập.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 14),
                          FilledButton(
                            onPressed: () =>
                                Navigator.pushNamed(context, '/login'),
                            child: const Text('Đăng nhập'),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : _buildBody(context, session),
        );
      },
    );
  }
}

class _TopNotificationBanner extends StatefulWidget {
  final String tieuDe;
  final String noiDung;
  final bool isOverdue;
  final bool isSuccess;
  final VoidCallback onDismiss;

  const _TopNotificationBanner({
    required this.tieuDe,
    required this.noiDung,
    required this.isOverdue,
    required this.isSuccess,
    required this.onDismiss,
  });

  @override
  State<_TopNotificationBanner> createState() => _TopNotificationBannerState();
}

class _TopNotificationBannerState extends State<_TopNotificationBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _offsetAnim;
  late final Animation<double> _fadeAnim;
  Timer? _autoCloseTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _offsetAnim = Tween<Offset>(
      begin: const Offset(0, -1.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _fadeAnim = CurvedAnimation(parent: _controller, curve: Curves.easeOut);

    _controller.forward();
    _autoCloseTimer = Timer(const Duration(seconds: 5), _close);
  }

  Future<void> _close() async {
    _autoCloseTimer?.cancel();
    if (mounted) {
      await _controller.reverse();
    }
    widget.onDismiss();
  }

  @override
  void dispose() {
    _autoCloseTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color accentColor;
    final Color bgTint;
    final IconData icon;
    final String badgeText;

    if (widget.isOverdue) {
      accentColor = const Color(0xFFDC2626);
      bgTint = const Color(0xFFFEF2F2);
      icon = Icons.warning_amber_rounded;
      badgeText = 'QUÁ HẠN';
    } else if (widget.isSuccess) {
      accentColor = const Color(0xFF059669);
      bgTint = const Color(0xFFECFDF5);
      icon = Icons.check_circle_rounded;
      badgeText = 'THÀNH CÔNG';
    } else {
      accentColor = const Color(0xFFD97706);
      bgTint = const Color(0xFFFFFBEB);
      icon = Icons.notifications_active_rounded;
      badgeText = 'NHẮC LỊCH';
    }

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: SlideTransition(
                position: _offsetAnim,
                child: FadeTransition(
                  opacity: _fadeAnim,
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: accentColor.withValues(alpha: 0.35),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(15),
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border(
                              left: BorderSide(color: accentColor, width: 5),
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: bgTint,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(icon, color: accentColor, size: 22),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: bgTint,
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                          ),
                                          child: Text(
                                            badgeText,
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.4,
                                              color: accentColor,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            widget.tieuDe,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFF0F172A),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (widget.noiDung.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        widget.noiDung,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          height: 1.35,
                                          color: Color(0xFF475569),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: _close,
                                child: const Padding(
                                  padding: EdgeInsets.all(4),
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
