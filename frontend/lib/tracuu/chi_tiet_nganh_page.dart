import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../layout/layout.dart';

class ChiTietNganhPage extends StatefulWidget {
  final String maNganh;

  const ChiTietNganhPage({super.key, required this.maNganh});

  @override
  State<ChiTietNganhPage> createState() => _ChiTietNganhPageState();
}

class _ChiTietNganhPageState extends State<ChiTietNganhPage> {
  static const String _baseUrl = 'https://dacn-onwe.onrender.com/api';

  // Bảng màu xanh lá pha hồng pastel đồng bộ với trang Tra cứu ngành
  static const Color _mintLeaf = Color(0xFF2D8A68);
  static const Color _mintSoftBg = Color(0xFFEAF7F0);
  static const Color _mintBorder = Color(0xFFC3E5D4);
  static const Color _pastelRoseBg = Color(0xFFFDF0F5);
  static const Color _pastelRoseSurface = Color(0xFFFFF8FA);
  static const Color _pastelRoseBorder = Color(0xFFF4C8D8);
  static const Color _pastelRoseAccent = Color(0xFFD86B94);
  static const Color _pastelRoseBadge = Color(0xFFFBE1EA);
  static const Color _inkForest = Color(0xFF143D2D);

  dynamic _rawData;
  bool _loading = true;
  String? _error;
  int _selectedHocKyIndex = 0;

  @override
  void initState() {
    super.initState();
    _taiChiTiet();
  }

  dynamic _toStringMap(dynamic item) {
    final result = {};
    if (item is Map) {
      item.forEach((key, value) {
        result[key.toString()] = value;
      });
    }
    return result;
  }

  List _toMapList(dynamic source) {
    final list = [];
    if (source is Iterable) {
      for (final item in source) {
        if (item is Map) {
          list.add(_toStringMap(item));
        }
      }
    }
    return list;
  }

  Future<void> _taiChiTiet() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final res = await http
          .get(Uri.parse('$_baseUrl/nganh-hoc/${widget.maNganh}'))
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final payload = decoded is Map ? decoded['data'] : null;
        if (!mounted) return;
        setState(() {
          _rawData = payload;
          _selectedHocKyIndex = 0;
          _loading = false;
        });
      } else {
        throw Exception('HTTP ${res.statusCode}');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Lỗi tải chi tiết ngành: $e';
        _loading = false;
      });
    }
  }

  void _handleNav(BuildContext context, int index) {
    const routes = [
      '/',
      '/tra-cuu-nganh',
      '/mo-phong',
      '/thoi-khoa-bieu',
      '/canh-bao-hoc-phan',
    ];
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

  int _parseHocKy(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 1;
  }

  List _groupHocKySections(List khungList) {
    final grouped = {};
    for (final mh in khungList) {
      final hk = _parseHocKy(mh['hocKyDuKien']);
      if (grouped[hk] == null) {
        grouped[hk] = [];
      }
      grouped[hk].add(mh);
    }

    final sortedKeys = grouped.keys.toList();
    sortedKeys.sort((a, b) => (a as int).compareTo(b as int));

    final sections = [];
    for (final k in sortedKeys) {
      sections.add({'hocKy': k, 'monHoc': grouped[k] ?? []});
    }
    return sections;
  }

  Widget _buildLeftInfoAndClassesPanel(dynamic detailMap, List lopList) {
    final tenNganh = detailMap['tenNganh']?.toString() ?? '';
    final maNganh = detailMap['maNganh']?.toString() ?? widget.maNganh;
    final tenKhoa = detailMap['tenKhoa']?.toString() ?? '';
    final tinChiYeuCau = detailMap['tongTinChiYeuCau']?.toString() ?? '0';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Khung thông tin cơ bản của ngành
        Container(
          decoration: BoxDecoration(
            color: _mintSoftBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _mintBorder),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0F2D8A68),
                blurRadius: 14,
                offset: Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD2EFE0),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: _mintBorder),
                    ),
                    child: const Icon(
                      Icons.school_outlined,
                      color: _mintLeaf,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Thông tin cơ bản',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: _inkForest,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _pastelRoseBadge,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: _pastelRoseBorder),
                    ),
                    child: Text(
                      maNganh,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF9E3B61),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                tenNganh,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: _inkForest,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 12),
              _InfoRowItem(
                icon: Icons.tag_rounded,
                label: 'Mã ngành',
                value: maNganh,
              ),
              const SizedBox(height: 8),
              _InfoRowItem(
                icon: Icons.account_balance_outlined,
                label: 'Khoa',
                value: tenKhoa,
              ),
              const SizedBox(height: 8),
              _InfoRowItem(
                icon: Icons.workspace_premium_outlined,
                label: 'Tổng tín chỉ yêu cầu',
                value: '$tinChiYeuCau tín chỉ',
                highlightRose: true,
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Khung các lớp hành chính của ngành
        Container(
          decoration: BoxDecoration(
            color: _pastelRoseSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _pastelRoseBorder),
            boxShadow: const [
              BoxShadow(
                color: Color(0x12D86B94),
                blurRadius: 14,
                offset: Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 20,
                    decoration: BoxDecoration(
                      color: _pastelRoseAccent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Lớp hành chính',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: _inkForest,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _mintSoftBg,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: _mintBorder),
                    ),
                    child: Text(
                      '${lopList.length} lớp',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: _mintLeaf,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (lopList.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _pastelRoseBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _pastelRoseBorder),
                  ),
                  child: const Text(
                    'Chưa có lớp hành chính thuộc ngành này.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Color(0xFF8B294E)),
                  ),
                )
              else
                for (final lop in lopList)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _pastelRoseBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          lop['tenLopHanhChinh']?.toString() ?? '',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: _inkForest,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Mã lớp: ${lop['maLopHanhChinh']} • Khóa: ${lop['khoaHoc']}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF456355),
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRightCurriculumPanel(List khungList) {
    final hocKySections = _groupHocKySections(khungList);
    final totalPages = hocKySections.length;
    final safeIndex = totalPages == 0
        ? 0
        : (_selectedHocKyIndex < 0
              ? 0
              : (_selectedHocKyIndex >= totalPages
                    ? totalPages - 1
                    : _selectedHocKyIndex));
    final currentSection = totalPages == 0 ? null : hocKySections[safeIndex];
    final currentMonList = currentSection == null
        ? []
        : (currentSection['monHoc'] as List);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _mintBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0E2D8A68),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _pastelRoseBadge,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: _pastelRoseBorder),
                ),
                child: const Icon(
                  Icons.menu_book_rounded,
                  color: _pastelRoseAccent,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Chương trình đào tạo theo học kỳ',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: _inkForest,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _mintSoftBg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: _mintBorder),
                ),
                child: Text(
                  '${khungList.length} môn',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _mintLeaf,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (totalPages == 0)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _pastelRoseBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _pastelRoseBorder),
              ),
              child: const Center(
                child: Text(
                  'Chưa có môn học trong chương trình khung của ngành này.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF8B294E),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            )
          else ...[
            // Thanh chọn học kỳ trực tiếp
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (int i = 0; i < totalPages; i++)
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => setState(() => _selectedHocKyIndex = i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: i == safeIndex ? _mintLeaf : _mintSoftBg,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: i == safeIndex ? _mintLeaf : _mintBorder,
                        ),
                      ),
                      child: Text(
                        'HK ${hocKySections[i]['hocKy']}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: i == safeIndex ? Colors.white : _inkForest,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            // Khung học kỳ đang xem
            Container(
              decoration: BoxDecoration(
                color: _mintSoftBg.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _mintBorder),
              ),
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: _mintLeaf,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Học kỳ ${currentSection!['hocKy']}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        '${currentMonList.length} học phần',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: _inkForest,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (final mh in currentMonList)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _pastelRoseSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _pastelRoseBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            runAlignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 420,
                                ),
                                child: Text(
                                  '${mh['tenMonHoc']} (${mh['maMonHoc']})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: _inkForest,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: mh['batBuoc'] == true
                                      ? _pastelRoseBadge
                                      : _mintSoftBg,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: mh['batBuoc'] == true
                                        ? _pastelRoseBorder
                                        : _mintBorder,
                                  ),
                                ),
                                child: Text(
                                  mh['batBuoc'] == true
                                      ? 'Bắt buộc'
                                      : 'Tự chọn',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: mh['batBuoc'] == true
                                        ? const Color(0xFF9E3B61)
                                        : _mintLeaf,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'HK dự kiến: ${mh['hocKyDuKien']} • ${mh['soTinChi']} TC '
                            '(LT: ${mh['soTietLyThuyet']}, TH: ${mh['soTietThucHanh']})'
                            '${mh['maMonTienQuyet'] != null ? ' • Tiên quyết: ${mh['maMonTienQuyet']}' : ''}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF456355),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Điều khiển phân trang học kỳ (Trước / Trang / Sau)
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              runAlignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: safeIndex > 0
                      ? () =>
                            setState(() => _selectedHocKyIndex = safeIndex - 1)
                      : null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _inkForest,
                    side: const BorderSide(color: _mintBorder),
                    backgroundColor: _mintSoftBg,
                  ),
                  icon: const Icon(Icons.chevron_left_rounded, size: 18),
                  label: const Text('Kỳ trước'),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _pastelRoseBadge,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: _pastelRoseBorder),
                  ),
                  child: Text(
                    'Trang ${safeIndex + 1} / $totalPages',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF9E3B61),
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: safeIndex < totalPages - 1
                      ? () =>
                            setState(() => _selectedHocKyIndex = safeIndex + 1)
                      : null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _inkForest,
                    side: const BorderSide(color: _mintBorder),
                    backgroundColor: _mintSoftBg,
                  ),
                  icon: const Icon(Icons.chevron_right_rounded, size: 18),
                  label: const Text('Kỳ sau'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detailMap = _rawData is Map ? _toStringMap(_rawData) : null;
    final khungList = detailMap == null
        ? []
        : _toMapList(detailMap['chuongTrinhKhung']);
    final lopList = detailMap == null
        ? []
        : _toMapList(detailMap['lopHanhChinh']);
    final isWide = MediaQuery.sizeOf(context).width >= 820;

    return AppLayout(
      title: 'Chi tiết ngành ${widget.maNganh}',
      currentIndex: 1,
      onNavTap: (index) => _handleNav(context, index),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _mintLeaf))
          : _error != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: _taiChiTiet,
                    style: FilledButton.styleFrom(
                      backgroundColor: _mintLeaf,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            )
          : detailMap == null
          ? const Center(child: Text('Không có dữ liệu'))
          : isWide
          ? SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 340,
                    child: _buildLeftInfoAndClassesPanel(detailMap, lopList),
                  ),
                  const SizedBox(width: 16),
                  Expanded(child: _buildRightCurriculumPanel(khungList)),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.symmetric(vertical: 16),
              children: [
                _buildLeftInfoAndClassesPanel(detailMap, lopList),
                const SizedBox(height: 14),
                _buildRightCurriculumPanel(khungList),
              ],
            ),
    );
  }
}

class _InfoRowItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool highlightRose;

  const _InfoRowItem({
    required this.icon,
    required this.label,
    required this.value,
    this.highlightRose = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: highlightRose ? const Color(0xFFFFF8FA) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: highlightRose
              ? const Color(0xFFF4C8D8)
              : const Color(0xFFC3E5D4),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 17,
            color: highlightRose
                ? const Color(0xFFD86B94)
                : const Color(0xFF2D8A68),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF456355)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: highlightRose
                    ? const Color(0xFF9E3B61)
                    : const Color(0xFF143D2D),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
