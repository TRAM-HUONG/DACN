import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';
import '../layout/layout.dart';

class DonNghiHocPage extends StatefulWidget {
  const DonNghiHocPage({super.key});

  @override
  State<DonNghiHocPage> createState() => _DonNghiHocPageState();
}

class _DonNghiHocPageState extends State<DonNghiHocPage> {
  static const String _baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://dacn-onwe.onrender.com',
  );

  static const Set<String> _imageExts = {'png', 'jpg', 'jpeg', 'webp', 'gif'};

  final _formKey = GlobalKey<FormState>();
  final _lyDoController = TextEditingController();

  DateTime? _tuNgay;
  DateTime? _denNgay;
  String? _selectedMaLopHocPhan;

  PlatformFile? _selectedFile;
  bool _loadingMeta = false;
  bool _submitting = false;
  String? _errorMessage;

  List _lopHocPhanList = [];
  List _donList = [];

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void dispose() {
    _lyDoController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  bool _isImageFileName(String? name) {
    if (name == null || !name.contains('.')) return false;
    final ext = name.split('.').last.toLowerCase();
    return _imageExts.contains(ext);
  }

  String? _buildFileUrl(String? minhChungUrl) {
    if (minhChungUrl == null || minhChungUrl.trim().isEmpty) return null;
    final trimmed = minhChungUrl.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final normalized = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '$_baseUrl$normalized';
  }

  Map<String, String> _buildHeaders() {
    final session = AuthSession.instance;
    final headers = <String, String>{};
    if (session.token != null && session.token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer ${session.token}';
    }
    if (session.userCode != null && session.userCode!.isNotEmpty) {
      headers['x-user-code'] = session.userCode!;
    }
    return headers;
  }

  Map<String, dynamic> _safeJsonMap(String body) {
    if (body.trim().isEmpty) return {};
    final decoded = jsonDecode(body);
    return decoded is Map<String, dynamic> ? decoded : {};
  }

  Future<void> _loadInitialData() async {
    final session = AuthSession.instance;
    if (!session.isStudent) {
      setState(() {
        _lopHocPhanList = [];
        _donList = [];
        _errorMessage = null;
      });
      return;
    }

    setState(() {
      _loadingMeta = true;
      _errorMessage = null;
    });

    try {
      final userCode = Uri.encodeQueryComponent(session.userCode ?? '');
      final headers = _buildHeaders();

      final donRes = await http.get(
        Uri.parse('$_baseUrl/api/don-nghi-hoc?userCode=$userCode'),
        headers: headers,
      );

      final donJson = _safeJsonMap(donRes.body);

      if (donRes.statusCode == 200 && donJson['success'] == true) {
        final rawLhp = donJson['lopHocPhan'];
        if (rawLhp is List) {
          _lopHocPhanList = List.from(
            rawLhp.map((e) => Map<String, dynamic>.from(e as Map)),
          );
        }

        _donList = List.from(
          (donJson['data'] as List? ?? []).map(
            (e) => Map<String, dynamic>.from(e as Map),
          ),
        );
      } else {
        _errorMessage =
            donJson['message']?.toString() ??
            'Không tải được lịch sử đơn (HTTP ${donRes.statusCode})';
      }
    } catch (e) {
      _errorMessage = 'Lỗi kết nối máy chủ: $e';
    } finally {
      if (mounted) {
        setState(() => _loadingMeta = false);
      }
    }
  }

  Future<void> _pickTuNgay() async {
    final now = DateTime.now();
    final initial = _tuNgay ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null) {
      setState(() {
        _tuNgay = picked;
        if (_denNgay != null && _denNgay!.isBefore(picked)) {
          _denNgay = picked;
        }
      });
    }
  }

  Future<void> _pickDenNgay() async {
    final base = _tuNgay ?? DateTime.now();
    final initial = _denNgay != null && !_denNgay!.isBefore(base)
        ? _denNgay!
        : base;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: base,
      lastDate: DateTime(base.year + 2),
    );
    if (picked != null) {
      setState(() => _denNgay = picked);
    }
  }

  Future<void> _pickMinhChung() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['png', 'jpg', 'jpeg', 'webp', 'pdf', 'doc', 'docx'],
        withData: true,
      );
      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        if (file.size > 10 * 1024 * 1024) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Tệp minh chứng tối đa 10MB')),
          );
          return;
        }
        setState(() => _selectedFile = file);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Không chọn được tệp: $e')));
    }
  }

  Future<void> _submitDon() async {
    final session = AuthSession.instance;
    if (!session.isStudent) return;

    if (!_formKey.currentState!.validate()) return;

    if (_tuNgay == null || _denNgay == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn Từ ngày và Đến ngày')),
      );
      return;
    }

    if (_denNgay!.isBefore(_tuNgay!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đến ngày không được nhỏ hơn Từ ngày')),
      );
      return;
    }

    setState(() => _submitting = true);

    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$_baseUrl/api/don-nghi-hoc'),
      );

      request.headers.addAll(_buildHeaders());
      request.fields['userCode'] = session.userCode ?? '';
      request.fields['tuNgay'] = _formatDate(_tuNgay!);
      request.fields['denNgay'] = _formatDate(_denNgay!);
      request.fields['lyDo'] = _lyDoController.text.trim();
      if (_selectedMaLopHocPhan != null && _selectedMaLopHocPhan!.isNotEmpty) {
        request.fields['maLopHocPhan'] = _selectedMaLopHocPhan!;
      }

      if (_selectedFile != null) {
        final file = _selectedFile!;
        if (file.bytes != null) {
          request.files.add(
            http.MultipartFile.fromBytes(
              'minhChung',
              file.bytes!,
              filename: file.name,
            ),
          );
        } else if (file.path != null && file.path!.isNotEmpty) {
          request.files.add(
            await http.MultipartFile.fromPath(
              'minhChung',
              file.path!,
              filename: file.name,
            ),
          );
        }
      }

      final streamedRes = await request.send();
      final responseBody = await streamedRes.stream.bytesToString();
      final decoded = _safeJsonMap(responseBody);

      if (streamedRes.statusCode == 201 && decoded['success'] == true) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              decoded['message']?.toString() ??
                  'Nộp đơn xin nghỉ phép thành công',
            ),
          ),
        );
        _lyDoController.clear();
        setState(() {
          _tuNgay = null;
          _denNgay = null;
          _selectedMaLopHocPhan = null;
          _selectedFile = null;
        });
        await _loadInitialData();
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(decoded['message']?.toString() ?? 'Nộp đơn thất bại'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Lỗi gửi đơn: $e')));
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _deleteDon(Map<String, dynamic> don) async {
    final session = AuthSession.instance;
    if (!session.isStudent) return;

    final maDon = don['MaDon'];
    if (maDon == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận xóa đơn'),
        content: const Text(
          'Bạn có chắc chắn muốn xóa đơn xin nghỉ phép này không?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final userCode = Uri.encodeQueryComponent(session.userCode ?? '');
      final res = await http.delete(
        Uri.parse('$_baseUrl/api/don-nghi-hoc/$maDon?userCode=$userCode'),
        headers: _buildHeaders(),
      );
      final decoded = _safeJsonMap(res.body);

      if (!mounted) return;
      if (res.statusCode == 200 && decoded['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              decoded['message']?.toString() ?? 'Đã xóa đơn xin nghỉ phép',
            ),
          ),
        );
        await _loadInitialData();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              decoded['message']?.toString() ?? 'Không thể xóa đơn',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Lỗi xóa đơn: $e')));
    }
  }

  Widget _buildFilePreviewBox() {
    final file = _selectedFile;
    if (file == null) {
      return const Text(
        'Chưa chọn tệp minh chứng (hỗ trợ ảnh PNG/JPG/WEBP hoặc tệp PDF/DOC/DOCX, tối đa 10MB).',
        style: TextStyle(fontSize: 13),
      );
    }

    final isImage = _isImageFileName(file.name);
    final Uint8List? bytes = file.bytes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              isImage ? Icons.image_outlined : Icons.attach_file_rounded,
              color: const Color(0xFF1F7A5C),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${file.name} (${(file.size / 1024).toStringAsFixed(1)} KB)',
                style: const TextStyle(fontWeight: FontWeight.w600),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            IconButton(
              tooltip: 'Xóa tệp đã chọn',
              onPressed: () => setState(() => _selectedFile = null),
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
        if (isImage && bytes != null) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(bytes, height: 180, fit: BoxFit.contain),
          ),
        ],
      ],
    );
  }

  Widget _buildMinhChungWidget(String? minhChungUrl) {
    final fullUrl = _buildFileUrl(minhChungUrl);
    if (fullUrl == null) {
      return const Text(
        'Minh chứng: Không có tệp đính kèm',
        style: TextStyle(fontSize: 13),
      );
    }

    if (_isImageFileName(minhChungUrl)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Minh chứng: $minhChungUrl',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              fullUrl,
              height: 170,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Text('Tệp minh chứng: $fullUrl'),
            ),
          ),
        ],
      );
    }

    return Text(
      'Minh chứng tệp: $fullUrl',
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: Color(0xFF1F7A5C),
      ),
    );
  }

  Widget _buildStudentContent(BuildContext context, AuthSession session) {
    final colorScheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nộp đơn xin nghỉ phép',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Sinh viên: ${session.fullName ?? ''} (${session.userCode ?? ''})',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: colorScheme.onSurface.withValues(alpha: 0.78),
                      ),
                    ),
                    const SizedBox(height: 18),
                    DropdownButtonFormField<String?>(
                      isExpanded: true,
                      initialValue: _selectedMaLopHocPhan,
                      decoration: const InputDecoration(
                        labelText: 'Lớp học phần (tùy chọn)',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text(
                            'Nghỉ toàn bộ / Chưa chọn lớp học phần',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ..._lopHocPhanList.map((lhp) {
                          final code = lhp['MaLopHocPhan']?.toString() ?? '';
                          final tenMon = lhp['TenMonHoc']?.toString() ?? '';
                          final nhom = lhp['TenNhom']?.toString() ?? '';
                          return DropdownMenuItem<String?>(
                            value: code,
                            child: Text(
                              '$code - $tenMon ($nhom)',
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }),
                      ],
                      onChanged: (val) =>
                          setState(() => _selectedMaLopHocPhan = val),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickTuNgay,
                            icon: const Icon(
                              Icons.date_range_rounded,
                              size: 18,
                            ),
                            label: Text(
                              _tuNgay == null
                                  ? 'Từ ngày *'
                                  : 'Từ: ${_formatDate(_tuNgay!)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickDenNgay,
                            icon: const Icon(
                              Icons.event_available_rounded,
                              size: 18,
                            ),
                            label: Text(
                              _denNgay == null
                                  ? 'Đến ngày *'
                                  : 'Đến: ${_formatDate(_denNgay!)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _lyDoController,
                      maxLines: 3,
                      maxLength: 500,
                      decoration: const InputDecoration(
                        labelText: 'Lý do xin nghỉ phép *',
                        hintText: 'Nhập lý do nghỉ học...',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final text = (value ?? '').trim();
                        if (text.length < 3) {
                          return 'Vui lòng nhập lý do ít nhất 3 ký tự';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F9F5),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFC6E3D5)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ElevatedButton.icon(
                            onPressed: _pickMinhChung,
                            icon: const Icon(Icons.upload_file_rounded),
                            label: const Text('Chọn ảnh / tệp minh chứng'),
                          ),
                          const SizedBox(height: 10),
                          _buildFilePreviewBox(),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _submitting ? null : _submitDon,
                        icon: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded),
                        label: Text(
                          _submitting
                              ? 'Đang gửi đơn...'
                              : 'Gửi đơn xin nghỉ phép',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            'Danh sách đơn đã nộp',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          if (_errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _errorMessage!,
                style: TextStyle(color: colorScheme.error),
              ),
            ),
          if (_loadingMeta)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_donList.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Text('Bạn chưa nộp đơn xin nghỉ phép nào.'),
              ),
            )
          else
            ..._donList.map((don) {
              final donMap = Map<String, dynamic>.from(don as Map);
              final tu = _parseDate(donMap['TuNgay']);
              final den = _parseDate(donMap['DenNgay']);
              final trangThai =
                  donMap['TrangThaiDuyet']?.toString() ?? 'ChoDuyet';
              final lyDo = donMap['LyDo']?.toString() ?? '';
              final maLhp = donMap['MaLopHocPhan']?.toString();
              final tenMon = donMap['TenMonHoc']?.toString();
              final minhChungUrl = donMap['MinhChungUrl']?.toString();

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(14),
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
                          Text(
                            'Nghỉ: ${tu != null ? _formatDate(tu) : ''} -> ${den != null ? _formatDate(den) : ''}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(trangThai),
                          ),
                        ],
                      ),
                      if (maLhp != null && maLhp.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Lớp học phần: $maLhp${tenMon != null ? ' - $tenMon' : ''}',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Text('Lý do: $lyDo'),
                      const SizedBox(height: 10),
                      _buildMinhChungWidget(minhChungUrl),
                      if (trangThai == 'ChoDuyet') ...[
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton.icon(
                            onPressed: () => _deleteDon(donMap),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                            ),
                            label: const Text('Xóa đơn'),
                          ),
                        ),
                      ],
                    ],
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
          title: 'Nộp đơn nghỉ học',
          currentIndex: 5,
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
                            'Vui lòng đăng nhập bằng tài khoản sinh viên để nộp đơn xin nghỉ phép.',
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
              : _buildStudentContent(context, session),
        );
      },
    );
  }
}
