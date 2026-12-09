import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';

class ParentNoticesPage extends StatefulWidget {
  final String apiBase;
  final String? maPhuHuynh;
  final String? maSinhVien;
  final List? initialNotices;

  const ParentNoticesPage({
    super.key,
    this.apiBase = 'https://dacn-onwe.onrender.com/api',
    this.maPhuHuynh,
    this.maSinhVien,
    this.initialNotices,
  });

  @override
  State<ParentNoticesPage> createState() => _ParentNoticesPageState();
}

class _ParentNoticesPageState extends State<ParentNoticesPage> {
  static const Color _bgDarkEmerald = Color(0xFF14362B);
  static const Color _cardEmerald = Color(0xFF1D493B);
  static const Color _borderEmerald = Color(0xFF397A64);
  static const Color _accentMint = Color(0xFF6EE7B7);
  static const Color _textLight = Color(0xFFECFDF5);
  static const Color _textMuted = Color(0xFFA7F3D0);

  bool _isLoading = false;
  late String _maPhuHuynh;
  String _maSinhVien = '';
  List _notices = [];

  @override
  void initState() {
    super.initState();
    _maPhuHuynh = (widget.maPhuHuynh ?? AuthSession.instance.userCode ?? '')
        .trim();
    _maSinhVien = (widget.maSinhVien ?? '').trim();

    if (widget.initialNotices != null) {
      _notices = widget.initialNotices!
          .whereType()
          .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
          .toList();
    } else {
      _fetchNotices();
    }
  }

  Future<void> _fetchNotices() async {
    if (_maPhuHuynh.isEmpty) return;
    setState(() => _isLoading = true);
    try {
      final query = _maSinhVien.isNotEmpty
          ? '?maSinhVien=${Uri.encodeComponent(_maSinhVien)}'
          : '';
      final res = await http
          .get(
            Uri.parse(
              '${widget.apiBase}/phu-huynh/$_maPhuHuynh/dashboard$query',
            ),
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final active =
            (body['activeStudent'] as Map?)?.cast<String, dynamic>() ?? {};
        final list = (body['notices'] as List? ?? [])
            .whereType()
            .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
            .toList();
        if (!mounted) return;
        setState(() {
          _maSinhVien = (active['MaSinhVien'] ?? '').toString();
          _notices = list;
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _replyNotice(int index) async {
    final item = _notices[index];
    final controller = TextEditingController(
      text: (item['NoiDungPhanHoi'] ?? '').toString(),
    );

    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardEmerald,
        title: const Text(
          'Phản hồi thông báo nhà trường',
          style: TextStyle(color: _textLight, fontSize: 16),
        ),
        content: TextField(
          controller: controller,
          maxLines: 3,
          style: const TextStyle(color: _textLight),
          decoration: const InputDecoration(
            hintText: 'Nhập nội dung xác nhận đã nhận thông báo...',
            hintStyle: TextStyle(color: _textMuted, fontSize: 13),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy', style: TextStyle(color: _textMuted)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            style: FilledButton.styleFrom(
              backgroundColor: _accentMint,
              foregroundColor: _bgDarkEmerald,
            ),
            child: const Text('Gửi'),
          ),
        ],
      ),
    );

    if (text == null) return;

    final maThongBao = item['MaThongBao'];
    final res = await http.post(
      Uri.parse(
        '${widget.apiBase}/phu-huynh/$_maPhuHuynh/thong-bao/$maThongBao/phan-hoi',
      ),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'MaSinhVien': _maSinhVien, 'NoiDungPhanHoi': text}),
    );

    if (res.statusCode == 200 && mounted) {
      setState(() {
        _notices[index]['DaDoc'] = 1;
        if (text.isNotEmpty) {
          _notices[index]['NoiDungPhanHoi'] = text;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã gửi phản hồi thông báo nhà trường.')),
      );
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
          'Thông báo nhà trường',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: _accentMint))
          : _notices.isEmpty
          ? const Center(
              child: Text(
                'Hiện chưa có thông báo chính thức nào.',
                style: TextStyle(color: _textMuted),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _notices.length,
              itemBuilder: (context, index) {
                final n = _notices[index];
                final reply = (n['NoiDungPhanHoi'] ?? '').toString();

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
                      const SizedBox(height: 6),
                      Text(
                        'Người đăng: ${n['NguoiDang'] ?? '-'}',
                        style: const TextStyle(color: _textMuted, fontSize: 12),
                      ),
                      if (reply.isNotEmpty) ...[
                        const Divider(color: _borderEmerald, height: 18),
                        Text(
                          'Phản hồi của phụ huynh: $reply',
                          style: const TextStyle(
                            color: _accentMint,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton.icon(
                          onPressed: () => _replyNotice(index),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _accentMint,
                            side: const BorderSide(color: _accentMint),
                          ),
                          icon: const Icon(
                            Icons.mark_email_read_outlined,
                            size: 17,
                          ),
                          label: Text(
                            reply.isEmpty
                                ? 'Xác nhận & Phản hồi'
                                : 'Sửa phản hồi',
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
