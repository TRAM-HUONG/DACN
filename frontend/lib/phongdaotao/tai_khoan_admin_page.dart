import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';
import '../layout/layout.dart';

class TaiKhoanAdminPage extends StatefulWidget {
  const TaiKhoanAdminPage({super.key});

  @override
  State<TaiKhoanAdminPage> createState() {
    return _TaiKhoanAdminPageState();
  }
}

class _TaiKhoanAdminPageState extends State<TaiKhoanAdminPage> {
  static const String _baseUrl = 'https://dacn-onwe.onrender.com/api/tai-khoan';
  static const int _pageSize = 5;

  final TextEditingController _searchController = TextEditingController();
  String _selectedRole = 'TatCa';
  String _selectedStatus = 'TatCa';

  bool _isLoading = true;
  String? _errorMessage;
  var _accounts = [];
  var _classes = [];
  int _currentPage = 1;

  static const _roles = [
    ['TatCa', 'Tất cả vai trò'],
    ['PhongDaoTao', 'Phòng Đào Tạo'],
    ['GiangVien', 'Giảng viên'],
    ['CoVanHocTap', 'Cố vấn học tập'],
    ['SinhVien', 'Sinh viên'],
    ['PhuHuynh', 'Phụ huynh'],
  ];

  @override
  void initState() {
    super.initState();
    _fetchAccounts();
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

  int get _totalPages {
    if (_accounts.length <= _pageSize) return 1;
    return (_accounts.length + _pageSize - 1) ~/ _pageSize;
  }

  int get _safeCurrentPage {
    final total = _totalPages;
    if (_currentPage < 1) return 1;
    if (_currentPage > total) return total;
    return _currentPage;
  }

  List _pagedAccounts() {
    if (_accounts.length <= _pageSize) {
      return _accounts;
    }
    final page = _safeCurrentPage;
    final startIndex = (page - 1) * _pageSize;
    var endIndex = startIndex + _pageSize;
    if (endIndex > _accounts.length) {
      endIndex = _accounts.length;
    }
    return _accounts.sublist(startIndex, endIndex);
  }

  void _goToPage(int page) {
    final total = _totalPages;
    var target = page;
    if (target < 1) target = 1;
    if (target > total) target = total;
    if (target == _currentPage) return;
    setState(() {
      _currentPage = target;
    });
  }

  Future<void> _fetchAccounts({bool resetPage = true}) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      if (resetPage) {
        _currentPage = 1;
      }
    });

    try {
      final queryParams = <String, String>{};
      if (_searchController.text.trim().isNotEmpty) {
        queryParams['search'] = _searchController.text.trim();
      }
      if (_selectedRole != 'TatCa') {
        queryParams['role'] = _selectedRole;
      }
      if (_selectedStatus != 'TatCa') {
        queryParams['status'] = _selectedStatus;
      }

      final uri = Uri.parse(_baseUrl)
          .replace(queryParameters: queryParams.isEmpty ? null : queryParams);
      final response = await http
          .get(uri, headers: _headers())
          .timeout(const Duration(seconds: 10));
      final body = jsonDecode(response.body);

      if (response.statusCode == 200 && body is Map) {
        final nextAccounts = [];
        if (body['data'] is List) {
          for (final item in body['data']) {
            if (item is Map) {
              nextAccounts.add(Map<String, dynamic>.from(item));
            }
          }
        }

        final nextClasses = [];
        if (body['classes'] is List) {
          for (final item in body['classes']) {
            if (item is Map) {
              nextClasses.add(Map<String, dynamic>.from(item));
            }
          }
        }

        var nextPage = _currentPage;
        final maxPages = nextAccounts.length <= _pageSize
            ? 1
            : (nextAccounts.length + _pageSize - 1) ~/ _pageSize;
        if (nextPage > maxPages) {
          nextPage = maxPages;
        }
        if (nextPage < 1) {
          nextPage = 1;
        }

        setState(() {
          _accounts = nextAccounts;
          _classes = nextClasses;
          _currentPage = nextPage;
        });
      } else {
        setState(() {
          _errorMessage = body is Map && body['message'] != null
              ? body['message'].toString()
              : 'Không thể tải danh sách tài khoản.';
        });
      }
    } catch (_) {
      setState(() {
        _errorMessage = 'Không thể kết nối máy chủ backend. Hãy kiểm tra dịch vụ ở cổng 8080.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  bool _isActive(Map acc) {
    final val = acc['TrangThaiHoatDong'];
    if (val is bool) return val;
    if (val is num) return val == 1;
    return val.toString() == '1' || val.toString().toLowerCase() == 'true';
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

  List<DropdownMenuItem<String>> _buildRoleItems(bool includeAll) {
    final items = <DropdownMenuItem<String>>[];
    for (final r in _roles) {
      final code = r[0];
      final label = r[1];
      if (!includeAll && code == 'TatCa') continue;
      items.add(
        DropdownMenuItem<String>(
          value: code,
          child: Text(label, overflow: TextOverflow.ellipsis),
        ),
      );
    }
    return items;
  }

  List<DropdownMenuItem<String>> _buildClassItems() {
    final items = <DropdownMenuItem<String>>[];
    for (final c in _classes) {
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

  List<DropdownMenuItem<String>> _buildStatusItems() {
    return const [
      DropdownMenuItem<String>(value: 'TatCa', child: Text('Mọi trạng thái')),
      DropdownMenuItem<String>(value: '1', child: Text('Đang hoạt động')),
      DropdownMenuItem<String>(value: '0', child: Text('Đã khóa')),
    ];
  }

  Future<void> _openAccountFormDialog({Map? existing}) async {
    final isEdit = existing != null;
    final formKey = GlobalKey<FormState>();

    final maController = TextEditingController(
      text: existing?['MaNguoiDung']?.toString() ?? '',
    );
    final usernameController = TextEditingController(
      text: existing?['TenDangNhap']?.toString() ?? '',
    );
    final passwordController = TextEditingController();
    final fullNameController = TextEditingController(
      text: existing?['HoTen']?.toString() ?? '',
    );
    final emailController = TextEditingController(
      text: existing?['Email']?.toString() ?? '',
    );
    final phoneController = TextEditingController(
      text: existing?['SoDienThoai']?.toString() ?? '',
    );
    final linkedSvController = TextEditingController();
    final relationController = TextEditingController(text: 'Phụ huynh');

    var role = existing?['VaiTro']?.toString() ?? 'SinhVien';
    var selectedClass = existing?['MaLopHanhChinh']?.toString();
    if ((selectedClass == null || selectedClass.isEmpty) &&
        _classes.isNotEmpty) {
      selectedClass = _classes.first['MaLopHanhChinh']?.toString();
    }
    var active = existing != null ? _isActive(existing) : true;
    var submitting = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final fields = <Widget>[];

            if (!isEdit) {
              fields.add(
                TextFormField(
                  controller: maController,
                  decoration: const InputDecoration(
                    labelText: 'Mã người dùng *',
                    hintText: 'VD: ND_SV99 hoặc ND_GV03',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Nhập mã người dùng';
                    }
                    return null;
                  },
                ),
              );
              fields.add(const SizedBox(height: 10));
              fields.add(
                TextFormField(
                  controller: usernameController,
                  decoration: const InputDecoration(
                    labelText: 'Tên đăng nhập / MSSV *',
                    hintText: 'VD: 1250080099 hoặc gv_nam',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Nhập tên đăng nhập';
                    }
                    return null;
                  },
                ),
              );
              fields.add(const SizedBox(height: 10));
              fields.add(
                TextFormField(
                  controller: passwordController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Mật khẩu khởi tạo *',
                  ),
                  validator: (v) {
                    if (v == null || v.length < 6) {
                      return 'Mật khẩu tối thiểu 6 ký tự';
                    }
                    return null;
                  },
                ),
              );
              fields.add(const SizedBox(height: 10));
            }

            fields.add(
              TextFormField(
                controller: fullNameController,
                decoration: const InputDecoration(labelText: 'Họ và tên *'),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Nhập họ và tên';
                  }
                  return null;
                },
              ),
            );
            fields.add(const SizedBox(height: 10));

            fields.add(
              DropdownButtonFormField<String>(
                value: role,
                decoration: const InputDecoration(labelText: 'Vai trò *'),
                items: _buildRoleItems(false),
                onChanged: (v) {
                  if (v != null) {
                    setDialogState(() {
                      role = v;
                    });
                  }
                },
              ),
            );

            if (role == 'SinhVien') {
              fields.add(const SizedBox(height: 10));
              fields.add(
                DropdownButtonFormField<String>(
                  value: selectedClass,
                  decoration: const InputDecoration(
                    labelText: 'Lớp hành chính *',
                  ),
                  items: _buildClassItems(),
                  validator: (v) {
                    if (role == 'SinhVien' && (v == null || v.isEmpty)) {
                      return 'Chọn lớp hành chính';
                    }
                    return null;
                  },
                  onChanged: (v) {
                    setDialogState(() {
                      selectedClass = v;
                    });
                  },
                ),
              );
            }

            if (!isEdit && role == 'PhuHuynh') {
              fields.add(const SizedBox(height: 10));
              fields.add(
                TextFormField(
                  controller: linkedSvController,
                  decoration: const InputDecoration(
                    labelText: 'Mã sinh viên liên kết (tùy chọn)',
                    hintText: 'VD: 1250080066',
                  ),
                ),
              );
              fields.add(const SizedBox(height: 10));
              fields.add(
                TextFormField(
                  controller: relationController,
                  decoration: const InputDecoration(
                    labelText: 'Mối quan hệ',
                    hintText: 'Cha / Mẹ / Phụ huynh',
                  ),
                ),
              );
            }

            fields.add(const SizedBox(height: 10));
            fields.add(
              TextFormField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
            );
            fields.add(const SizedBox(height: 10));
            fields.add(
              TextFormField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Số điện thoại'),
              ),
            );
            fields.add(const SizedBox(height: 10));
            fields.add(
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeColor: const Color(0xFF1F7A5C),
                title: const Text('Trạng thái hoạt động'),
                value: active,
                onChanged: (v) {
                  setDialogState(() {
                    active = v;
                  });
                },
              ),
            );

            return AlertDialog(
              backgroundColor: const Color(0xFFFCFDFC),
              title: Text(
                isEdit ? 'Cập nhật tài khoản' : 'Cấp tài khoản mới',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F382A),
                ),
              ),
              content: SizedBox(
                width: 460,
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: fields,
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: submitting ? null : () => Navigator.pop(ctx),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          setDialogState(() {
                            submitting = true;
                          });

                          try {
                            final payload = <String, dynamic>{
                              'hoTen': fullNameController.text.trim(),
                              'email': emailController.text.trim(),
                              'soDienThoai': phoneController.text.trim(),
                              'vaiTro': role,
                              'trangThaiHoatDong': active,
                            };

                            if (role == 'SinhVien' && selectedClass != null) {
                              payload['maLopHanhChinh'] = selectedClass;
                            }

                            if (!isEdit) {
                              payload['maNguoiDung'] = maController.text.trim();
                              payload['tenDangNhap'] = usernameController.text
                                  .trim();
                              payload['matKhau'] = passwordController.text;
                              if (role == 'PhuHuynh' &&
                                  linkedSvController.text.trim().isNotEmpty) {
                                payload['maSinhVienLienKet'] =
                                    linkedSvController.text.trim();
                              }
                              if (role == 'PhuHuynh') {
                                payload['moiQuanHe'] = relationController.text
                                    .trim();
                              }
                            }

                            final res = isEdit
                                ? await http.put(
                                    Uri.parse(
                                      '$_baseUrl/${existing['MaNguoiDung']}',
                                    ),
                                    headers: _headers(),
                                    body: jsonEncode(payload),
                                  )
                                : await http.post(
                                    Uri.parse(_baseUrl),
                                    headers: _headers(),
                                    body: jsonEncode(payload),
                                  );

                            final resBody = jsonDecode(res.body);
                            if (res.statusCode == 200 ||
                                res.statusCode == 201) {
                              if (ctx.mounted) Navigator.pop(ctx);
                              _showSnack(
                                resBody is Map && resBody['message'] != null
                                    ? resBody['message'].toString()
                                    : 'Lưu tài khoản thành công.',
                              );
                              await _fetchAccounts(resetPage: !isEdit);
                            } else {
                              _showSnack(
                                resBody is Map && resBody['message'] != null
                                    ? resBody['message'].toString()
                                    : 'Thao tác thất bại.',
                                isError: true,
                              );
                            }
                          } catch (_) {
                            _showSnack(
                              'Lỗi kết nối khi lưu tài khoản.',
                              isError: true,
                            );
                          } finally {
                            if (ctx.mounted) {
                              setDialogState(() {
                                submitting = false;
                              });
                            }
                          }
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1F7A5C),
                  ),
                  child: Text(isEdit ? 'Lưu thay đổi' : 'Tạo tài khoản'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _openResetPasswordDialog(Map account) async {
    final formKey = GlobalKey<FormState>();
    final passController = TextEditingController();
    var submitting = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFFFCFDFC),
              title: const Text(
                'Đặt lại mật khẩu',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F382A),
                ),
              ),
              content: SizedBox(
                width: 400,
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Tài khoản: ${account['HoTen']} (${account['TenDangNhap']})',
                        style: const TextStyle(fontSize: 13),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: passController,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Mật khẩu mới *',
                        ),
                        validator: (v) {
                          if (v == null || v.trim().length < 6) {
                            return 'Mật khẩu mới tối thiểu 6 ký tự';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: submitting ? null : () => Navigator.pop(ctx),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          setDialogState(() {
                            submitting = true;
                          });
                          try {
                            final res = await http.patch(
                              Uri.parse(
                                '$_baseUrl/${account['MaNguoiDung']}/reset-mat-khau',
                              ),
                              headers: _headers(),
                              body: jsonEncode({
                                'matKhauMoi': passController.text.trim(),
                              }),
                            );
                            final resBody = jsonDecode(res.body);
                            if (res.statusCode == 200) {
                              if (ctx.mounted) Navigator.pop(ctx);
                              _showSnack(
                                resBody is Map && resBody['message'] != null
                                    ? resBody['message'].toString()
                                    : 'Đã đặt lại mật khẩu.',
                              );
                            } else {
                              _showSnack(
                                resBody is Map && resBody['message'] != null
                                    ? resBody['message'].toString()
                                    : 'Không thể đặt lại mật khẩu.',
                                isError: true,
                              );
                            }
                          } catch (_) {
                            _showSnack(
                              'Lỗi kết nối khi đặt lại mật khẩu.',
                              isError: true,
                            );
                          } finally {
                            if (ctx.mounted) {
                              setDialogState(() {
                                submitting = false;
                              });
                            }
                          }
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1F7A5C),
                  ),
                  child: const Text('Xác nhận'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _toggleAccountStatus(Map account) async {
    final nextActive = !_isActive(account);
    try {
      final res = await http.patch(
        Uri.parse('$_baseUrl/${account['MaNguoiDung']}/trang-thai'),
        headers: _headers(),
        body: jsonEncode({'trangThaiHoatDong': nextActive}),
      );
      final resBody = jsonDecode(res.body);
      if (res.statusCode == 200) {
        _showSnack(
          resBody is Map && resBody['message'] != null
              ? resBody['message'].toString()
              : (nextActive ? 'Đã mở khóa tài khoản.' : 'Đã khóa tài khoản.'),
        );
        await _fetchAccounts(resetPage: false);
      } else {
        _showSnack(
          resBody is Map && resBody['message'] != null
              ? resBody['message'].toString()
              : 'Không thể đổi trạng thái.',
          isError: true,
        );
      }
    } catch (_) {
      _showSnack('Lỗi kết nối khi cập nhật trạng thái.', isError: true);
    }
  }

  Future<void> _confirmAndDeleteAccount(Map account) async {
    final maNguoiDung = account['MaNguoiDung']?.toString() ?? '';
    final hoTen = account['HoTen']?.toString() ?? '';
    final tenDangNhap = account['TenDangNhap']?.toString() ?? '';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFFFCFDFC),
          title: const Text(
            'Xác nhận xóa tài khoản',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: Color(0xFF9B1C1C),
            ),
          ),
          content: Text(
            'Bạn có chắc muốn xóa tài khoản "$hoTen" ($tenDangNhap — $maNguoiDung)? Hành động này không thể hoàn tác.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF9B1C1C),
                foregroundColor: Colors.white,
              ),
              child: const Text('Xóa'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      final res = await http.delete(
        Uri.parse('$_baseUrl/$maNguoiDung'),
        headers: _headers(),
      );
      final resBody = jsonDecode(res.body);
      if (res.statusCode == 200) {
        _showSnack(
          resBody is Map && resBody['message'] != null
              ? resBody['message'].toString()
              : 'Đã xóa tài khoản thành công.',
        );
        await _fetchAccounts(resetPage: false);
      } else {
        _showSnack(
          resBody is Map && resBody['message'] != null
              ? resBody['message'].toString()
              : 'Không thể xóa tài khoản.',
          isError: true,
        );
      }
    } catch (_) {
      _showSnack('Lỗi kết nối khi xóa tài khoản.', isError: true);
    }
  }

  Widget _buildPaginationBar(ColorScheme colors) {
    final totalItems = _accounts.length;
    if (totalItems <= _pageSize) {
      return const SizedBox.shrink();
    }

    final totalPages = _totalPages;
    final currentPage = _safeCurrentPage;
    final startItem = (currentPage - 1) * _pageSize + 1;
    var endItem = currentPage * _pageSize;
    if (endItem > totalItems) {
      endItem = totalItems;
    }

    final pageButtons = <Widget>[];
    pageButtons.add(
      OutlinedButton.icon(
        onPressed: currentPage > 1 ? () => _goToPage(currentPage - 1) : null,
        icon: const Icon(Icons.chevron_left_rounded, size: 18),
        label: const Text('Trước'),
      ),
    );

    for (var p = 1; p <= totalPages; p++) {
      final isSelected = p == currentPage;
      pageButtons.add(
        isSelected
            ? FilledButton(
                onPressed: () => _goToPage(p),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF1F7A5C),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(40, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: Text('$p'),
              )
            : OutlinedButton(
                onPressed: () => _goToPage(p),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(40, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: Text('$p'),
              ),
      );
    }

    pageButtons.add(
      OutlinedButton.icon(
        onPressed: currentPage < totalPages
            ? () => _goToPage(currentPage + 1)
            : null,
        icon: const Icon(Icons.chevron_right_rounded, size: 18),
        label: const Text('Sau'),
      ),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          runAlignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            Text(
              'Hiển thị $startItem–$endItem / $totalItems người dùng (Trang $currentPage/$totalPages)',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: colors.onSurface.withValues(alpha: 0.8),
              ),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: pageButtons,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWide = screenWidth >= 820;

    final children = <Widget>[
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            runAlignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isWide ? 620 : screenWidth - 52,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Quản lý tài khoản người dùng',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Cấp tài khoản Sinh viên, Phụ huynh, Giảng viên, CVHT, Phòng Đào Tạo; khóa/mở và đặt lại mật khẩu.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.onSurface.withValues(alpha: 0.76),
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => _openAccountFormDialog(),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF1F7A5C),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                ),
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                label: const Text(
                  'Cấp tài khoản',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: isWide ? 320 : double.infinity,
                child: TextField(
                  controller: _searchController,
                  onSubmitted: (_) => _fetchAccounts(resetPage: true),
                  decoration: InputDecoration(
                    hintText: 'Tìm mã, tên đăng nhập, họ tên, MSSV...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFFF2F9F5),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFC6E3D5)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFC6E3D5)),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: isWide ? 195 : double.infinity,
                child: DropdownButtonFormField<String>(
                  value: _selectedRole,
                  isExpanded: true,
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFFF2F9F5),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFC6E3D5)),
                    ),
                  ),
                  items: _buildRoleItems(true),
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _selectedRole = v;
                      });
                      _fetchAccounts(resetPage: true);
                    }
                  },
                ),
              ),
              SizedBox(
                width: isWide ? 175 : double.infinity,
                child: DropdownButtonFormField<String>(
                  value: _selectedStatus,
                  isExpanded: true,
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFFF2F9F5),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFC6E3D5)),
                    ),
                  ),
                  items: _buildStatusItems(),
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _selectedStatus = v;
                      });
                      _fetchAccounts(resetPage: true);
                    }
                  },
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => _fetchAccounts(resetPage: true),
                icon: const Icon(Icons.filter_alt_outlined, size: 18),
                label: const Text('Lọc'),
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
    } else if (_accounts.isEmpty) {
      children.add(
        const Card(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Text('Không có tài khoản nào khớp điều kiện lọc.'),
          ),
        ),
      );
    } else {
      final visibleAccounts = _pagedAccounts();
      for (final acc in visibleAccounts) {
        children.add(
          _AccountCard(
            account: acc,
            isActive: _isActive(acc),
            onEdit: () => _openAccountFormDialog(existing: acc),
            onResetPassword: () => _openResetPasswordDialog(acc),
            onToggleStatus: () => _toggleAccountStatus(acc),
            onDelete: () => _confirmAndDeleteAccount(acc),
          ),
        );
        children.add(const SizedBox(height: 10));
      }
      children.add(_buildPaginationBar(colors));
    }

    return AppLayout(
      title: 'Cấp tài khoản & Reset mật khẩu',
      currentIndex: 1,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(0, 14, 0, 24),
        children: children,
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  final Map account;
  final bool isActive;
  final VoidCallback onEdit;
  final VoidCallback onResetPassword;
  final VoidCallback onToggleStatus;
  final VoidCallback onDelete;

  const _AccountCard({
    required this.account,
    required this.isActive,
    required this.onEdit,
    required this.onResetPassword,
    required this.onToggleStatus,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final role = account['VaiTro']?.toString() ?? '';
    final maSv = account['MaSinhVien']?.toString() ?? '';
    final lop = account['MaLopHanhChinh']?.toString() ?? '';
    final svLienKet = account['DanhSachMaSinhVienLienKet']?.toString() ?? '';
    final email = account['Email']?.toString() ?? '';
    final phone = account['SoDienThoai']?.toString() ?? '';

    final metaItems = <Widget>[
      Text(
        'Mã ND: ${account['MaNguoiDung'] ?? ''}',
        style: const TextStyle(fontSize: 12.5),
      ),
      Text(
        'Tài khoản: ${account['TenDangNhap'] ?? ''}',
        style: const TextStyle(fontSize: 12.5),
      ),
    ];

    if (maSv.isNotEmpty) {
      metaItems.add(
        Text('MSSV: $maSv', style: const TextStyle(fontSize: 12.5)),
      );
    }
    if (lop.isNotEmpty) {
      metaItems.add(Text('Lớp: $lop', style: const TextStyle(fontSize: 12.5)));
    }
    if (svLienKet.isNotEmpty) {
      metaItems.add(
        Text('SV liên kết: $svLienKet', style: const TextStyle(fontSize: 12.5)),
      );
    }
    if (email.isNotEmpty) {
      metaItems.add(
        Text('Email: $email', style: const TextStyle(fontSize: 12.5)),
      );
    }
    if (phone.isNotEmpty) {
      metaItems.add(
        Text('SĐT: $phone', style: const TextStyle(fontSize: 12.5)),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              runAlignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      account['HoTen']?.toString() ?? '',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: colors.onSurface,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD0EFE0),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        role,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F382A),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isActive
                            ? const Color(0xFFD1FAE5)
                            : const Color(0xFFFDE8E8),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        isActive ? 'Hoạt động' : 'Đã khóa',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: isActive
                              ? const Color(0xFF065F46)
                              : const Color(0xFF9B1C1C),
                        ),
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Sửa'),
                    ),
                    OutlinedButton.icon(
                      onPressed: onResetPassword,
                      icon: const Icon(Icons.key_rounded, size: 16),
                      label: const Text('Reset MK'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: onToggleStatus,
                      style: FilledButton.styleFrom(
                        backgroundColor: isActive
                            ? const Color(0xFFFDE8E8)
                            : const Color(0xFFD1FAE5),
                        foregroundColor: isActive
                            ? const Color(0xFF9B1C1C)
                            : const Color(0xFF065F46),
                      ),
                      icon: Icon(
                        isActive
                            ? Icons.lock_outline_rounded
                            : Icons.lock_open_rounded,
                        size: 16,
                      ),
                      label: Text(isActive ? 'Khóa' : 'Mở khóa'),
                    ),
                    OutlinedButton.icon(
                      onPressed: onDelete,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF9B1C1C),
                        side: const BorderSide(color: Color(0xFFF5B7B7)),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 16),
                      label: const Text('Xóa'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 16, runSpacing: 4, children: metaItems),
          ],
        ),
      ),
    );
  }
}
