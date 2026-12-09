import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';
import '../layout/layout.dart';
import '../services/socket_service.dart';

class StudentNoticesPage extends StatefulWidget {
  const StudentNoticesPage({super.key});

  @override
  State createState() {
    return _StudentNoticesPageState();
  }
}

class _StudentNoticesPageState extends State {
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
  String _sourceFilter = 'ALL'; // ALL | PDT | CVHT
  var _allItems = [];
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

  bool _isAdvisorEntry(Map item) {
    final raw = [
      item['NguoiGui'],
      item['TenNguoiGui'],
      item['LoaiNguoiGui'],
      item['VaiTroNguoiGui'],
      item['MaNguoiGui'],
      item['LoaiCanhBao'],
      item['Nguon'],
    ].join(' ').toLowerCase();

    return raw.contains('covan') ||
        raw.contains('cvht') ||
        raw.contains('co_van') ||
        raw.contains('thu_co_van') ||
        raw.contains('thucovan');
  }

  String _uniqueKeyOf(Map item) {
    final src = (item['_source'] ?? '').toString();
    final type = (item['LoaiThongBao'] ?? item['LoaiCanhBao'] ?? '').toString();
    final id = (item['MaThongBao'] ?? item['MaCanhBao'] ?? '').toString();
    final title = (item['TieuDe'] ?? '').toString();
    final sem = (item['MaHocKy'] ?? '').toString();
    return '$src|$type|$id|$title|$sem';
  }

  @override
  void initState() {
    super.initState();
    final mssv = (AuthSession.instance.userCode ?? '').trim();
    if (mssv.isNotEmpty) {
      SocketService.instance.connect(mssv);
    }
    _notifSub = SocketService.instance.onNotification.listen((data) {
      if (!mounted) return;
      _fetchAllNotifications(silent: true);
      final mapData = _asMap(data);
      final title = (mapData['title'] ?? 'Có cảnh báo / thông báo mới')
          .toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('🔔 $title'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: _cardElevated,
        ),
      );
    });
    _fetchAllNotifications();
  }

  @override
  void dispose() {
    _notifSub?.cancel();
    super.dispose();
  }

  Future _fetchAllNotifications({bool silent = false}) async {
    final mssv = (AuthSession.instance.userCode ?? '').trim();
    if (mssv.isEmpty) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Không tìm thấy Mã sinh viên từ phiên đăng nhập.';
      });
      return;
    }

    if (!silent) {
      if (!mounted) return;
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final noticesRes = await http
          .get(Uri.parse('$_apiBase/thong-bao/sinh-vien/$mssv'))
          .timeout(const Duration(seconds: 10));
      final noticesBody = _asMap(jsonDecode(noticesRes.body));

      final combined = [];
      final seenKeys = [];

      void addUniqueItem(Map entry) {
        final key = _uniqueKeyOf(entry);
        if (!seenKeys.contains(key)) {
          seenKeys.add(key);
          combined.add(entry);
        }
      }

      if (noticesRes.statusCode == 200) {
        for (final rawN in _asMapList(noticesBody['notices'])) {
          final n = _asMap(rawN);
          final isAdvisorNotice = _isAdvisorEntry(n);
          addUniqueItem({
            ...n,
            '_source': isAdvisorNotice ? 'CVHT' : 'PDT',
            '_senderLabel': isAdvisorNotice
                ? 'Cố vấn học tập'
                : 'Phòng Đào tạo',
            '_canReply': n['MaThongBao'] != null,
          });
        }
      }

      // 1. Lấy cảnh báo từ các endpoint cảnh báo của sinh viên nếu có
      final warningEndpoints = [
        '$_apiBase/canh-bao/sinh-vien/$mssv',
        '$_apiBase/sinhvien/$mssv/canh-bao',
        '$_apiBase/canh-bao-hoc-tap/sinh-vien/$mssv',
      ];

      for (final url in warningEndpoints) {
        try {
          final cbRes = await http
              .get(Uri.parse(url))
              .timeout(const Duration(seconds: 10));
          if (cbRes.statusCode == 200) {
            final cbBody = _asMap(jsonDecode(cbRes.body));
            final rawList = [];
            for (final key in [
              'warnings',
              'canhBao',
              'courseAlerts',
              'advisorLetters',
              'studentAffairsAlerts',
              'data',
              'items',
              'notices',
            ]) {
              for (final item in _asMapList(cbBody[key])) {
                rawList.add(_asMap(item));
              }
            }

            for (final w in rawList) {
              final isAdvisor = _isAdvisorEntry(w);
              final mucCanhBao = (w['MucCanhBao'] ?? '').toString().trim();
              final tenMon = (w['TenMonHoc'] ?? '').toString().trim();
              final fallbackTitle = mucCanhBao.isNotEmpty
                  ? (tenMon.isNotEmpty ? '$mucCanhBao - $tenMon' : mucCanhBao)
                  : 'Cảnh báo học tập';
              addUniqueItem({
                'MaCanhBao': w['MaCanhBao'] ?? w['MaThongBao'],
                'MaThongBao': w['MaThongBao'] ?? w['MaCanhBao'],
                'TieuDe': (w['TieuDe'] ?? fallbackTitle).toString(),
                'NoiDung': w['LyDo'] ?? w['NoiDung'] ?? '',
                'LoaiThongBao': isAdvisor ? 'CanhBaoCvht' : 'CanhBaoPdt',
                'MaHocKy': w['MaHocKy'],
                'DaDoc':
                    w['DaDoc'] == true ||
                    w['DaDoc'] == 1 ||
                    w['DaXem'] == true ||
                    w['DaXem'] == 1 ||
                    w['DaXuLy'] == true ||
                    w['DaXuLy'] == 1,
                '_source': isAdvisor ? 'CVHT' : 'PDT',
                '_senderLabel': isAdvisor ? 'Cố vấn học tập' : 'Phòng Đào tạo',
                '_canReply': false,
              });
            }
            if (rawList.isNotEmpty) break;
          }
        } catch (_) {}
      }

      // 2. Lấy warnings từ /api/sinhvien/:mssv/bang-diem (mặc định coi là Phòng Đào tạo trừ khi rõ ràng là CVHT)
      try {
        final svRes = await http
            .get(Uri.parse('$_apiBase/sinhvien/$mssv/bang-diem'))
            .timeout(const Duration(seconds: 10));
        if (svRes.statusCode == 200) {
          final svBody = _asMap(jsonDecode(svRes.body));
          for (final rawW in _asMapList(svBody['warnings'])) {
            final w = _asMap(rawW);
            final isAdvisor = _isAdvisorEntry(w);
            final mucCanhBao = (w['MucCanhBao'] ?? '').toString().trim();
            final title =
                (w['TieuDe'] ??
                        (mucCanhBao.isNotEmpty
                            ? mucCanhBao
                            : 'Cảnh báo học tập'))
                    .toString();
            addUniqueItem({
              'MaCanhBao': w['MaCanhBao'] ?? w['MaThongBao'],
              'MaThongBao': w['MaThongBao'] ?? w['MaCanhBao'],
              'TieuDe': title,
              'NoiDung': w['LyDo'] ?? w['NoiDung'] ?? '',
              'LoaiThongBao': isAdvisor ? 'CanhBaoCvht' : 'CanhBaoPdt',
              'MaHocKy': w['MaHocKy'],
              'DaDoc':
                  w['DaDoc'] == true ||
                  w['DaDoc'] == 1 ||
                  w['DaXem'] == true ||
                  w['DaXem'] == 1 ||
                  w['DaXuLy'] == true ||
                  w['DaXuLy'] == 1,
              '_source': isAdvisor ? 'CVHT' : 'PDT',
              '_senderLabel': isAdvisor ? 'Cố vấn học tập' : 'Phòng Đào tạo',
              '_canReply': false,
            });
          }
        }
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _allItems = combined;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Lỗi tải thông báo: $e';
      });
    }
  }

  Future _confirmAndReply(Map item) async {
    final mssv = (AuthSession.instance.userCode ?? '').trim();
    final maThongBao = item['MaThongBao'];
    if (maThongBao == null) return;

    final controller = TextEditingController(
      text: (item['NoiDungPhanHoi'] ?? '').toString(),
    );

    final reply = await showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: _cardEmerald,
          title: const Text(
            'Xác nhận & phản hồi thông báo',
            style: TextStyle(color: _textLight, fontSize: 16),
          ),
          content: TextField(
            controller: controller,
            maxLines: 3,
            style: const TextStyle(color: _textLight),
            decoration: const InputDecoration(
              hintText: 'Nhập nội dung phản hồi (hoặc để trống để xác nhận đã đọc)...',
              hintStyle: TextStyle(color: _textMuted, fontSize: 12.5),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
              },
              child: const Text('Hủy', style: TextStyle(color: _textMuted)),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx, controller.text.trim());
              },
              style: FilledButton.styleFrom(
                backgroundColor: _accentMint,
                foregroundColor: _bgDarkEmerald,
              ),
              child: const Text('Xác nhận'),
            ),
          ],
        );
      },
    );

    controller.dispose();
    if (reply == null) return;

    final res = await http.post(
      Uri.parse('$_apiBase/thong-bao/$maThongBao/sinh-vien/$mssv/phan-hoi'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'NoiDungPhanHoi': reply}),
    );

    if (res.statusCode == 200 && mounted) {
      setState(() {
        item['DaDoc'] = true;
        if (reply.toString().isNotEmpty) {
          item['NoiDungPhanHoi'] = reply;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = [];
    for (final rawItem in _allItems) {
      final item = _asMap(rawItem);
      if (_sourceFilter == 'ALL' || item['_source'] == _sourceFilter) {
        filtered.add(item);
      }
    }

    Widget bodyWidget;
    if (_isLoading) {
      bodyWidget = const Center(
        child: CircularProgressIndicator(color: _accentMint),
      );
    } else if (_errorMessage != null) {
      bodyWidget = Center(
        child: Text(
          _errorMessage!,
          textAlign: TextAlign.center,
          style: const TextStyle(color: _textLight),
        ),
      );
    } else {
      final listBody = filtered.isEmpty
          ? const Center(child: Text('Chưa có thông báo nào.'))
          : RefreshIndicator(
              onRefresh: _fetchAllNotifications,
              child: ListView.builder(
                padding: const EdgeInsets.only(bottom: 24),
                itemCount: filtered.length,
                itemBuilder: (_, index) {
                  final n = _asMap(filtered[index]);
                  final source = (n['_source'] ?? 'PDT').toString();
                  final senderLabel = (n['_senderLabel'] ?? 'Phòng Đào tạo')
                      .toString();
                  final type = (n['LoaiThongBao'] ?? '').toString();
                  final isRead = n['DaDoc'] == true || n['DaDoc'] == 1;
                  final reply = (n['NoiDungPhanHoi'] ?? '').toString();
                  final tkb = _asMapList(n['thoiKhoaBieu']);
                  final lecturers = _asMapList(n['danhSachGiangVien']);
                  final advisor = _asMap(n['coVanHocTap']);
                  final canReply = n['_canReply'] == true;

                  final headerChildren = <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: source == 'CVHT'
                            ? const Color(0xFF4A3512)
                            : _cardElevated,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: source == 'CVHT' ? _accentGold : _accentMint,
                        ),
                      ),
                      child: Text(
                        senderLabel,
                        style: TextStyle(
                          color: source == 'CVHT' ? _accentGold : _accentMint,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ];

                  if (n['MaHocKy'] != null) {
                    headerChildren.add(const SizedBox(width: 8));
                    headerChildren.add(
                      Text(
                        'HK ${n['MaHocKy']}',
                        style: const TextStyle(color: _textMuted, fontSize: 12),
                      ),
                    );
                  }

                  final cardChildren = <Widget>[
                    Row(children: headerChildren),
                    const SizedBox(height: 8),
                    Text(
                      '${n['TieuDe'] ?? ''}',
                      style: const TextStyle(
                        color: _accentMint,
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${n['NoiDung'] ?? ''}',
                      style: const TextStyle(color: _textLight, fontSize: 13),
                    ),
                  ];

                  if (type == 'ThoiKhoaBieu' && tkb.isNotEmpty) {
                    cardChildren.add(
                      const Divider(color: _borderEmerald, height: 18),
                    );
                    cardChildren.add(
                      const Text(
                        'THỜI KHÓA BIỂU',
                        style: TextStyle(
                          color: _accentGold,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    );
                    cardChildren.add(const SizedBox(height: 6));
                    for (final rawItem in tkb) {
                      final item = _asMap(rawItem);
                      cardChildren.add(
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _cardElevated,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _borderEmerald),
                          ),
                          child: Text(
                            '${item['MaMonHoc'] ?? ''} - ${item['TenMonHoc'] ?? ''}: ${item['LichHoc'] ?? '-'} (Phòng ${item['PhongHoc'] ?? '-'})',
                            style: const TextStyle(
                              color: _textLight,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      );
                    }
                  }

                  if (type == 'GiangVienCvht') {
                    if (advisor.isNotEmpty) {
                      cardChildren.add(
                        const Divider(color: _borderEmerald, height: 18),
                      );
                      cardChildren.add(
                        const Text(
                          'CỐ VẤN HỌC TẬP',
                          style: TextStyle(
                            color: _accentMint,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      );
                      cardChildren.add(const SizedBox(height: 6));
                      cardChildren.add(
                        Text(
                          '${advisor['HoTen'] ?? '-'} • SĐT: ${advisor['SoDienThoai'] ?? '-'} • Email: ${advisor['Email'] ?? '-'}',
                          style: const TextStyle(
                            color: _textLight,
                            fontSize: 12.5,
                          ),
                        ),
                      );
                    }
                    if (lecturers.isNotEmpty) {
                      cardChildren.add(
                        const Divider(color: _borderEmerald, height: 18),
                      );
                      cardChildren.add(
                        const Text(
                          'DANH SÁCH GIẢNG VIÊN BỘ MÔN',
                          style: TextStyle(
                            color: _accentGold,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      );
                      cardChildren.add(const SizedBox(height: 6));
                      for (final rawGv in lecturers) {
                        final gv = _asMap(rawGv);
                        cardChildren.add(
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: _cardElevated,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: _borderEmerald),
                            ),
                            child: Text(
                              '${gv['HoTen'] ?? '-'} (${gv['MaMonHoc'] ?? ''} - ${gv['TenMonHoc'] ?? ''}) • Email: ${gv['Email'] ?? '-'}',
                              style: const TextStyle(
                                color: _textLight,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        );
                      }
                    }
                  }

                  if (reply.isNotEmpty) {
                    cardChildren.add(
                      const Divider(color: _borderEmerald, height: 18),
                    );
                    cardChildren.add(
                      Text(
                        'Phản hồi của bạn: $reply',
                        style: const TextStyle(
                          color: _accentMint,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                  }

                  if (canReply) {
                    cardChildren.add(const SizedBox(height: 10));
                    cardChildren.add(
                      Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            _confirmAndReply(n);
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _accentMint,
                            side: const BorderSide(color: _accentMint),
                          ),
                          icon: const Icon(
                            Icons.mark_email_read_outlined,
                            size: 17,
                          ),
                          label: Text(
                            isRead ? 'Cập nhật phản hồi' : 'Xác nhận đã đọc',
                          ),
                        ),
                      ),
                    );
                  }

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _cardEmerald,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: source == 'CVHT'
                            ? _accentGold
                            : (isRead ? _borderEmerald : _accentMint),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: cardChildren,
                    ),
                  );
                },
              ),
            );

      bodyWidget = Column(
        children: [
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: Text('Tất cả (${_allItems.length})'),
                  selected: _sourceFilter == 'ALL',
                  onSelected: (_) {
                    setState(() {
                      _sourceFilter = 'ALL';
                    });
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Từ Phòng Đào tạo'),
                  selected: _sourceFilter == 'PDT',
                  onSelected: (_) {
                    setState(() {
                      _sourceFilter = 'PDT';
                    });
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Từ Cố vấn học tập'),
                  selected: _sourceFilter == 'CVHT',
                  onSelected: (_) {
                    setState(() {
                      _sourceFilter = 'CVHT';
                    });
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(child: listBody),
        ],
      );
    }

    return AppLayout(title: 'Thông báo', currentIndex: 4, body: bodyWidget);
  }
}
