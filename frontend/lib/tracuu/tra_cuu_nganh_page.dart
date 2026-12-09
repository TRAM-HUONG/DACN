import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../layout/layout.dart';
import 'chi_tiet_nganh_page.dart';

class TraCuuNganhPage extends StatefulWidget {
  const TraCuuNganhPage({super.key});

  @override
  State<TraCuuNganhPage> createState() => _TraCuuNganhPageState();
}

class _TraCuuNganhPageState extends State<TraCuuNganhPage> {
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

  // Bảng màu xanh lá pha hồng pastel
  static const Color _mintLeaf = Color(0xFF2D8A68);
  static const Color _mintSoftBg = Color(0xFFEAF7F0);
  static const Color _mintBorder = Color(0xFFC3E5D4);
  static const Color _pastelRoseBg = Color(0xFFFDF0F5);
  static const Color _pastelRoseSurface = Color(0xFFFFF8FA);
  static const Color _pastelRoseBorder = Color(0xFFF4C8D8);
  static const Color _pastelRoseAccent = Color(0xFFD86B94);
  static const Color _pastelRoseBadge = Color(0xFFFBE1EA);
  static const Color _inkForest = Color(0xFF143D2D);

  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;

  List<dynamic> _danhSachKhoa = [];
  String? _maKhoaDangChon;
  String? _nganhDangChon;

  List<dynamic> _danhSachNganh = [];
  bool _loadingKhoa = true;
  bool _loadingNganh = false;
  String? _errorKhoa;
  String? _errorNganh;

  @override
  void initState() {
    super.initState();
    _taiDanhSachKhoa();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String _) {
    setState(() {});
    if (_maKhoaDangChon == null || _maKhoaDangChon!.isEmpty) return;

    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        _timKiemNganh(tuKhoa: _searchController.text);
      }
    });
  }

  Future<void> _taiDanhSachKhoa() async {
    setState(() {
      _loadingKhoa = true;
      _errorKhoa = null;
    });

    try {
      final res = await http
          .get(Uri.parse('$_baseUrl/khoa'))
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final jsonMap = jsonDecode(res.body) as Map<String, dynamic>;
        final rawList = (jsonMap['data'] as List? ?? [])
            .whereType()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();

        if (!mounted) return;
        setState(() {
          _danhSachKhoa = rawList;
          _loadingKhoa = false;
        });
      } else {
        throw Exception('HTTP ${res.statusCode}');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorKhoa = 'Không tải được danh sách khoa: $e';
        _loadingKhoa = false;
      });
    }
  }

  Future<void> _chonKhoa(String? maKhoa) async {
    setState(() {
      _maKhoaDangChon = maKhoa;
      _nganhDangChon = null;
      _searchController.clear();
      _danhSachNganh = [];
      _errorNganh = null;
      _loadingNganh = maKhoa != null && maKhoa.isNotEmpty;
    });

    if (maKhoa == null || maKhoa.isEmpty) return;

    await _timKiemNganh(tuKhoa: '');
  }

  Future<void> _timKiemNganh({String tuKhoa = ''}) async {
    final maKhoa = _maKhoaDangChon;
    if (maKhoa == null || maKhoa.isEmpty) return;

    setState(() {
      _loadingNganh = true;
      _errorNganh = null;
    });

    try {
      final params = <String, String>{'maKhoa': maKhoa};
      if (tuKhoa.trim().isNotEmpty) {
        params['q'] = tuKhoa.trim();
      }

      final uri = Uri.parse('$_baseUrl/nganh-hoc')
          .replace(queryParameters: params);
      final res = await http.get(uri).timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final jsonMap = jsonDecode(res.body) as Map<String, dynamic>;
        final rawList = (jsonMap['data'] as List? ?? [])
            .whereType()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();

        if (!mounted) return;
        setState(() {
          _danhSachNganh = rawList;
          if (_nganhDangChon != null &&
              !rawList.any((n) => n['maNganh']?.toString() == _nganhDangChon)) {
            _nganhDangChon = null;
          }
          _loadingNganh = false;
        });
      } else {
        throw Exception('HTTP ${res.statusCode}');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorNganh = 'Lỗi tải danh sách ngành học: $e';
        _loadingNganh = false;
      });
    }
  }

  void _handleNav(BuildContext context, int index) {
    const routes = ['/', '/tra-cuu-nganh'];
    if (index < 0 || index >= routes.length) return;
    final target = routes[index];
    if (ModalRoute.of(context)?.settings.name != target) {
      Navigator.pushReplacementNamed(context, target);
    }
  }

  void _moChiTietNganh(String maNganh) {
    if (maNganh.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ChiTietNganhPage(maNganh: maNganh)),
    );
  }

  Widget _buildKhoaPanel({bool isCompact = false}) {
    final daChonKhoa = _maKhoaDangChon != null && _maKhoaDangChon!.isNotEmpty;

    return Container(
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
      padding: EdgeInsets.all(isCompact ? 14 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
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
                  Icons.account_balance_outlined,
                  color: _mintLeaf,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Chọn Khoa',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: _inkForest,
                  ),
                ),
              ),
              if (daChonKhoa)
                TextButton(
                  onPressed: () => _chonKhoa(null),
                  style: TextButton.styleFrom(
                    foregroundColor: _pastelRoseAccent,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Bỏ chọn',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            isCompact
                ? 'Chọn khoa từ danh sách thả xuống hoặc chạm vào thẻ khoa.'
                : 'Chọn khoa để tải danh sách ngành đào tạo ở khung bên phải.',
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.35,
              color: Color(0xFF3C6453),
            ),
          ),
          const SizedBox(height: 12),
          if (_loadingKhoa)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: LinearProgressIndicator(
                color: _mintLeaf,
                backgroundColor: Color(0xFFD5EDE1),
              ),
            )
          else if (_errorKhoa != null)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _pastelRoseBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _pastelRoseBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _errorKhoa!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF8B294E),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _taiDanhSachKhoa,
                      style: TextButton.styleFrom(foregroundColor: _mintLeaf),
                      child: const Text('Thử lại'),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            DropdownButtonFormField<String>(
              value: _maKhoaDangChon,
              isExpanded: true,
              dropdownColor: Colors.white,
              decoration: InputDecoration(
                hintText: '-- Chọn khoa --',
                prefixIcon: const Icon(
                  Icons.filter_list_rounded,
                  color: _mintLeaf,
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _mintBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _mintLeaf, width: 1.6),
                ),
              ),
              items: _danhSachKhoa.map((khoa) {
                final ma = khoa['maKhoa']?.toString() ?? '';
                final ten = khoa['tenKhoa']?.toString() ?? '';
                return DropdownMenuItem<String>(
                  value: ma,
                  child: Text(
                    '$ten ($ma)',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, color: _inkForest),
                  ),
                );
              }).toList(),
              onChanged: _chonKhoa,
            ),
            SizedBox(height: isCompact ? 10 : 12),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: isCompact ? 160 : 280),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _danhSachKhoa.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final khoa = _danhSachKhoa[index];
                  final ma = khoa['maKhoa']?.toString() ?? '';
                  final ten = khoa['tenKhoa']?.toString() ?? '';
                  final isSelected = _maKhoaDangChon == ma;

                  return Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _chonKhoa(isSelected ? null : ma),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? _pastelRoseBadge
                              : Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected ? _pastelRoseAccent : _mintBorder,
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? _pastelRoseAccent
                                    : _mintLeaf.withValues(alpha: 0.45),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ten,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: isSelected
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: _inkForest,
                                    ),
                                  ),
                                  Text(
                                    'Mã khoa: $ma',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: isSelected
                                          ? _pastelRoseAccent
                                          : _mintLeaf,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              isSelected
                                  ? Icons.check_circle_rounded
                                  : Icons.chevron_right_rounded,
                              size: 18,
                              color: isSelected ? _pastelRoseAccent : _mintLeaf,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSearchBox(bool daChonKhoa) {
    return Container(
      decoration: BoxDecoration(
        color: _pastelRoseSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _pastelRoseBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12D86B94),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runAlignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(
                    Icons.search_rounded,
                    color: _pastelRoseAccent,
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Tìm kiếm ngành học',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: _inkForest,
                    ),
                  ),
                ],
              ),
              if (daChonKhoa && _maKhoaDangChon != null)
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
                    'Khoa: $_maKhoaDangChon',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: _mintLeaf,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _searchController,
            enabled: daChonKhoa,
            style: const TextStyle(color: _inkForest, fontSize: 14),
            decoration: InputDecoration(
              hintText: daChonKhoa
                  ? 'Nhập tên hoặc mã ngành cần tìm...'
                  : 'Chọn Khoa để tìm kiếm ngành...',
              hintStyle: TextStyle(
                color: daChonKhoa
                    ? const Color(0xFF8A6875)
                    : const Color(0xFF7B9488),
                fontSize: 13.5,
              ),
              prefixIcon: Icon(
                Icons.search_rounded,
                color: daChonKhoa ? _pastelRoseAccent : const Color(0xFF7B9488),
              ),
              suffixIcon: (daChonKhoa && _searchController.text.isNotEmpty)
                  ? IconButton(
                      icon: const Icon(
                        Icons.clear_rounded,
                        color: _pastelRoseAccent,
                      ),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                        _timKiemNganh(tuKhoa: '');
                      },
                    )
                  : null,
              filled: true,
              fillColor: daChonKhoa ? Colors.white : _mintSoftBg,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: _pastelRoseBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: _pastelRoseAccent,
                  width: 1.6,
                ),
              ),
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: _mintBorder),
              ),
            ),
            onChanged: _onSearchChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildResultsPanel(bool daChonKhoa, {bool isCompact = false}) {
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
      padding: EdgeInsets.all(isCompact ? 14 : 16),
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
                  'Kết quả ngành đào tạo',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: _inkForest,
                  ),
                ),
              ),
              if (daChonKhoa && !_loadingNganh && _errorNganh == null)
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
                    '${_danhSachNganh.length} ngành',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF9E3B61),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: !daChonKhoa
                ? Container(
                    decoration: BoxDecoration(
                      color: _mintSoftBg.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _mintBorder),
                    ),
                    padding: const EdgeInsets.all(18),
                    child: Center(
                      child: Text(
                        isCompact
                            ? 'Hãy chọn Khoa ở trên để hiển thị danh sách ngành đào tạo.'
                            : 'Hãy chọn Khoa ở khung bên trái để hiển thị danh sách ngành đào tạo.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: _inkForest,
                          fontSize: 13.5,
                          height: 1.45,
                        ),
                      ),
                    ),
                  )
                : _loadingNganh
                ? const Center(
                    child: CircularProgressIndicator(color: _mintLeaf),
                  )
                : _errorNganh != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _errorNganh!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFF8B294E)),
                        ),
                        const SizedBox(height: 10),
                        FilledButton(
                          onPressed: () =>
                              _timKiemNganh(tuKhoa: _searchController.text),
                          style: FilledButton.styleFrom(
                            backgroundColor: _mintLeaf,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Thử lại'),
                        ),
                      ],
                    ),
                  )
                : _danhSachNganh.isEmpty
                ? Container(
                    decoration: BoxDecoration(
                      color: _pastelRoseBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _pastelRoseBorder),
                    ),
                    padding: const EdgeInsets.all(18),
                    child: const Center(
                      child: Text(
                        'Không có ngành phù hợp trong khoa này',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFF8B294E),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: _danhSachNganh.length,
                    itemBuilder: (context, index) {
                      final nganh = _danhSachNganh[index];
                      final maNganh = nganh['maNganh']?.toString() ?? '';
                      final tenNganh = nganh['tenNganh']?.toString() ?? '';
                      final tenKhoa = nganh['tenKhoa']?.toString() ?? '';
                      final tinChi =
                          nganh['tongTinChiYeuCau']?.toString() ?? '0';
                      final isSelected = _nganhDangChon == maNganh;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? _pastelRoseBadge
                              : _pastelRoseSurface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected
                                ? _pastelRoseAccent
                                : _pastelRoseBorder,
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            hoverColor: _pastelRoseBadge.withValues(
                              alpha: 0.65,
                            ),
                            onTap: () {
                              setState(() => _nganhDangChon = maNganh);
                              _moChiTietNganh(maNganh);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: _mintSoftBg,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: _mintBorder),
                                    ),
                                    child: const Icon(
                                      Icons.school_outlined,
                                      color: _mintLeaf,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '$tenNganh ($maNganh)',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14.5,
                                            color: _inkForest,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 4,
                                          children: [
                                            Text(
                                              'Khoa: $tenKhoa',
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                color: Color(0xFF456355),
                                              ),
                                            ),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: _mintSoftBg,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                border: Border.all(
                                                  color: _mintBorder,
                                                ),
                                              ),
                                              child: Text(
                                                '$tinChi tín chỉ',
                                                style: const TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: _mintLeaf,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: _pastelRoseBadge,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: const Icon(
                                      Icons.chevron_right_rounded,
                                      color: _pastelRoseAccent,
                                      size: 20,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final daChonKhoa = _maKhoaDangChon != null && _maKhoaDangChon!.isNotEmpty;
    final isWide = MediaQuery.sizeOf(context).width >= 820;

    return AppLayout(
      title: 'Tra cứu ngành đào tạo',
      currentIndex: 1,
      onNavTap: (index) => _handleNav(context, index),
      body: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: isWide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 300, child: _buildKhoaPanel()),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildSearchBox(daChonKhoa),
                        const SizedBox(height: 14),
                        Expanded(child: _buildResultsPanel(daChonKhoa)),
                      ],
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildKhoaPanel(isCompact: true),
                  const SizedBox(height: 12),
                  _buildSearchBox(daChonKhoa),
                  const SizedBox(height: 12),
                  Expanded(
                    child: _buildResultsPanel(daChonKhoa, isCompact: true),
                  ),
                ],
              ),
      ),
    );
  }
}
