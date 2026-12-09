import 'dart:convert';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../layout/layout.dart';

class VanBanPage extends StatefulWidget {
  const VanBanPage({super.key});

  @override
  State<VanBanPage> createState() => _VanBanPageState();
}

class _VanBanPageState extends State<VanBanPage> {
  // Đổi thành IP LAN của máy chạy backend (vd: 192.168.1.10) nếu test trên máy thật cùng Wi-Fi
  static const String _lanIp = '192.168.1.6';
  static const int _port = 8080;

  static String get _baseUrl {
    if (kIsWeb) {
      return 'https://dacn-onwe.onrender.com/api';
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'https://dacn-onwe.onrender.com/api';
      default:
        return 'https://dacn-onwe.onrender.com/api';
    }
  }

  final TextEditingController _searchController = TextEditingController();
  final List<String> _loaiList = const [
    'Tất cả',
    'Thông báo',
    'Công văn',
    'Quyết định',
  ];
  String _loaiDangChon = 'Tất cả';
  List<dynamic> _danhSach = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _taiDanhSach();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _taiDanhSach() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final params = <String, String>{};
      if (_searchController.text.trim().isNotEmpty) {
        params['q'] = _searchController.text.trim();
      }
      if (_loaiDangChon != 'Tất cả') {
        params['loai'] = _loaiDangChon;
      }

      final uri = Uri.parse('$_baseUrl/van-ban')
          .replace(queryParameters: params.isEmpty ? null : params);
      final res = await http.get(uri).timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body) as Map<String, dynamic>;
        final items = (decoded['data'] as List? ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();

        if (!mounted) return;
        setState(() {
          _danhSach = items;
          _loading = false;
        });
      } else {
        throw Exception('HTTP ${res.statusCode}');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Không tải được danh sách văn bản: $e';
        _loading = false;
      });
    }
  }

  Future<void> _moHoacTaiFile(int maVanBan) async {
    final url = Uri.parse('$_baseUrl/van-ban/$maVanBan/download');
    final ok = await launchUrl(url, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không mở được liên kết tải văn bản')),
      );
    }
  }

  void _xemChiTietDialog(Map<String, dynamic> vb) {
    final maVb = (vb['maVanBan'] as num?)?.toInt() ?? 0;
    final tenFile = vb['tenFileDinhKem']?.toString();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(vb['tieuDe']?.toString() ?? 'Chi tiết văn bản'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if ((vb['soKyHieu']?.toString() ?? '').isNotEmpty) ...[
                Text('Số ký hiệu: ${vb['soKyHieu']}'),
                const SizedBox(height: 4),
              ],
              Text('Loại: ${vb['loaiVanBan'] ?? ''}'),
              const SizedBox(height: 4),
              Text(
                'Ngày ban hành: ${(vb['ngayBanHanh']?.toString() ?? '').split('T').first}',
              ),
              const SizedBox(height: 10),
              Text(
                vb['noiDungTomTat']?.toString().isNotEmpty == true
                    ? vb['noiDungTomTat'].toString()
                    : 'Chưa có nội dung tóm tắt.',
              ),
            ],
          ),
        ),
        actions: [
          if (tenFile != null && tenFile.isNotEmpty)
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _moHoacTaiFile(maVb);
              },
              icon: const Icon(Icons.download),
              label: const Text('Tải file'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  void _handleNav(BuildContext context, int index) {
    const routes = ['/', '/tra-cuu-nganh', '/khung-dao-tao', '/lien-he'];
    if (index < 0 || index >= routes.length) return;
    final target = routes[index];
    if (ModalRoute.of(context)?.settings.name != target) {
      Navigator.pushReplacementNamed(context, target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return AppLayout(
      title: 'Văn bản chỉ đạo & Thông báo',
      currentIndex: 0,
      onNavTap: (index) => _handleNav(context, index),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Tìm số công văn, quyết định hoặc tiêu đề...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                          _taiDanhSach();
                        },
                      )
                    : null,
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (_) {
                setState(() {});
                _taiDanhSach();
              },
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _loaiList.map((loai) {
                  final selected = _loaiDangChon == loai;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(loai),
                      selected: selected,
                      onSelected: (_) {
                        setState(() => _loaiDangChon = loai);
                        _taiDanhSach();
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'THÔNG BÁO & VĂN BẢN MỚI',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 10),
                          FilledButton(
                            onPressed: _taiDanhSach,
                            child: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    )
                  : _danhSach.isEmpty
                  ? RefreshIndicator(
                      onRefresh: _taiDanhSach,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: const [
                          SizedBox(height: 80),
                          Center(child: Text('Không có văn bản nào')),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _taiDanhSach,
                      child: ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: _danhSach.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final vb = _danhSach[index];
                          final maVb = (vb['maVanBan'] as num?)?.toInt() ?? 0;
                          final soKyHieu = vb['soKyHieu']?.toString() ?? '';
                          final tieuDe = vb['tieuDe']?.toString() ?? '';
                          final ngay = (vb['ngayBanHanh']?.toString() ?? '')
                              .split('T')
                              .first;
                          final tenFile = vb['tenFileDinhKem']?.toString();

                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 6,
                            ),
                            leading: const Icon(Icons.chevron_right),
                            title: Text(
                              soKyHieu.isNotEmpty
                                  ? '[$soKyHieu] $tieuDe'
                                  : tieuDe,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text('${vb['loaiVanBan'] ?? ''} • $ngay'),
                            ),
                            trailing: (tenFile != null && tenFile.isNotEmpty)
                                ? IconButton(
                                    tooltip: 'Tải văn bản',
                                    icon: const Icon(
                                      Icons.file_download_outlined,
                                    ),
                                    onPressed: () => _moHoacTaiFile(maVb),
                                  )
                                : null,
                            onTap: () => _xemChiTietDialog(vb),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
