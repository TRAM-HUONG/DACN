import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../auth/auth_session.dart';
import '../layout/layout.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;
  int _navIndex = 0;

  static String get _loginUrl {
    if (Uri.base.host.isNotEmpty) {
      return 'http://${Uri.base.host}:https://dacn-onwe.onrender.com/api/auth/login';
    }
    return 'https://dacn-onwe.onrender.com/api/auth/login';
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await http
          .post(
            Uri.parse(_loginUrl),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'TenDangNhap': _usernameController.text.trim(),
              'MatKhau': _passwordController.text,
            }),
          )
          .timeout(const Duration(seconds: 10));

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data is Map<String, dynamic>) {
        final user = data['user'] is Map<String, dynamic> ? data['user'] : data;
        final token = (data['token'] ?? '').toString();
        final role =
            (user['VaiTro'] ??
                    user['vaiTro'] ??
                    data['VaiTro'] ??
                    data['role'] ??
                    '')
                .toString();
        final fullName =
            (user['HoTen'] ??
                    user['hoTen'] ??
                    data['HoTen'] ??
                    data['fullName'] ??
                    '')
                .toString();
        final userCode =
            (user['MaSinhVien'] ??
                    user['maSinhVien'] ??
                    user['MaNguoiDung'] ??
                    user['maNguoiDung'] ??
                    user['TenDangNhap'] ??
                    user['tenDangNhap'] ??
                    _usernameController.text.trim())
                .toString();
        final classCode =
            (user['MaLopHanhChinh'] ??
                    user['maLopHanhChinh'] ??
                    data['MaLopHanhChinh'] ??
                    data['classCode'])
                ?.toString();

        AuthSession.instance.login(
          token: token,
          role: role,
          fullName: fullName.isNotEmpty ? fullName : null,
          userCode: userCode.isNotEmpty ? userCode : null,
          classCode: classCode,
        );

        if (!mounted) return;
        Navigator.of(context).popUntil((route) => route.isFirst);
      } else {
        setState(() {
          _errorMessage =
              data['message']?.toString() ??
              'Tên đăng nhập hoặc mật khẩu không chính xác.';
        });
      }
    } catch (_) {
      setState(() {
        _errorMessage = 'Không thể kết nối tới backend. Hãy kiểm tra server Node.js đang chạy ở cổng 8080.';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _handleNavTap(int index) {
    setState(() => _navIndex = index);
    if (index == 0) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSplit = MediaQuery.sizeOf(context).width >= 820;

    return AppLayout(
      title: 'Đăng nhập hệ thống',
      currentIndex: _navIndex,
      onNavTap: _handleNavTap,
      onLoginTap: () {},
      body: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            vertical: isSplit ? 24 : 14,
            horizontal: isSplit ? 8 : 4,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: isSplit ? 920 : 460),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1E0E3B2C),
                    blurRadius: 28,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: isSplit
                    ? IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Expanded(flex: 5, child: _SchoolInfoPanel()),
                            Expanded(
                              flex: 6,
                              child: _LoginFormPanel(
                                formKey: _formKey,
                                usernameController: _usernameController,
                                passwordController: _passwordController,
                                obscurePassword: _obscurePassword,
                                isLoading: _isLoading,
                                errorMessage: _errorMessage,
                                onToggleObscure: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                onSubmit: _handleLogin,
                              ),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const _SchoolInfoPanel(compact: true),
                          _LoginFormPanel(
                            formKey: _formKey,
                            usernameController: _usernameController,
                            passwordController: _passwordController,
                            obscurePassword: _obscurePassword,
                            isLoading: _isLoading,
                            errorMessage: _errorMessage,
                            compact: true,
                            onToggleObscure: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                            onSubmit: _handleLogin,
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SchoolInfoPanel extends StatelessWidget {
  final bool compact;

  const _SchoolInfoPanel({this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(compact ? 18 : 30),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF1F7A5C), Color(0xFF349972)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.35),
                  ),
                ),
                child: const Icon(
                  Icons.school_rounded,
                  color: Colors.white,
                  size: 21,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'CỔNG THÔNG TIN ĐÀO TẠO',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Color(0xFFD1FAE5),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 14 : 28),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Trường Đại học',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: compact ? 19 : 21,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Hệ thống hỗ trợ học tập, tra cứu học phần, mô phỏng kết quả, thời khóa biểu và cảnh báo học tập dành cho sinh viên và phụ huynh.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              if (!compact) ...[
                const SizedBox(height: 22),
                const _InfoBullet(
                  icon: Icons.location_on_outlined,
                  text: '123 Nguyễn Văn Cừ, Quận 5, TP. Hồ Chí Minh',
                ),
                const SizedBox(height: 10),
                const _InfoBullet(
                  icon: Icons.phone_outlined,
                  text: '(028) 1234 5678 — Phòng Đào tạo (Giả lập)',
                ),
                const SizedBox(height: 10),
                const _InfoBullet(
                  icon: Icons.verified_user_outlined,
                  text: 'Sử dụng tài khoản MSSV hoặc Phụ huynh để truy cập',
                ),
              ],
            ],
          ),
          SizedBox(height: compact ? 12 : 24),
          Row(
            children: [
              Container(
                width: 22,
                height: 6,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(width: 6),
              for (int i = 0; i < 3; i++) ...[
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.45),
                    shape: BoxShape.circle,
                  ),
                ),
                if (i < 2) const SizedBox(width: 6),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoBullet extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoBullet({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: const Color(0xFFA7F3D0)),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: Color(0xFFECFDF5),
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}

class _LoginFormPanel extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController usernameController;
  final TextEditingController passwordController;
  final bool obscurePassword;
  final bool isLoading;
  final String? errorMessage;
  final bool compact;
  final VoidCallback onToggleObscure;
  final Future<void> Function() onSubmit;

  const _LoginFormPanel({
    required this.formKey,
    required this.usernameController,
    required this.passwordController,
    required this.obscurePassword,
    required this.isLoading,
    required this.errorMessage,
    this.compact = false,
    required this.onToggleObscure,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF102A22),
      padding: EdgeInsets.all(compact ? 18 : 28),
      child: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Đăng nhập',
              style: TextStyle(
                color: Colors.white,
                fontSize: compact ? 20 : 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Tài khoản Sinh viên hoặc Phụ huynh sẽ mở các chức năng tương ứng.',
              style: TextStyle(
                color: Color(0xFFA7C4B8),
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
            SizedBox(height: compact ? 16 : 20),
            if (errorMessage != null)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFDE8E8),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFF8B4B4)),
                ),
                child: Text(
                  errorMessage!,
                  style: const TextStyle(
                    color: Color(0xFF9B1C1C),
                    fontSize: 13,
                  ),
                ),
              ),
            const Text(
              'MÃ SỐ SINH VIÊN / TÊN ĐĂNG NHẬP',
              style: TextStyle(
                color: Color(0xFF86EFAC),
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: usernameController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Nhập MSSV hoặc tên đăng nhập',
                hintStyle: const TextStyle(color: Color(0xFF7B9B8E)),
                prefixIcon: const Icon(
                  Icons.person_outline_rounded,
                  color: Color(0xFF86EFAC),
                ),
                filled: true,
                fillColor: const Color(0xFF183B30),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF2B5E4D)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: Color(0xFF52B788),
                    width: 1.5,
                  ),
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFF87171)),
                ),
                focusedErrorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFF87171)),
                ),
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Vui lòng nhập tên đăng nhập'
                  : null,
            ),
            const SizedBox(height: 14),
            const Text(
              'MẬT KHẨU',
              style: TextStyle(
                color: Color(0xFF86EFAC),
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: passwordController,
              obscureText: obscurePassword,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: '••••••••',
                hintStyle: const TextStyle(color: Color(0xFF7B9B8E)),
                prefixIcon: const Icon(
                  Icons.lock_outline_rounded,
                  color: Color(0xFF86EFAC),
                ),
                suffixIcon: IconButton(
                  icon: Icon(
                    obscurePassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: const Color(0xFFA7C4B8),
                  ),
                  onPressed: onToggleObscure,
                ),
                filled: true,
                fillColor: const Color(0xFF183B30),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF2B5E4D)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: Color(0xFF52B788),
                    width: 1.5,
                  ),
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFF87171)),
                ),
                focusedErrorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFF87171)),
                ),
              ),
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Vui lòng nhập mật khẩu' : null,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: isLoading ? null : onSubmit,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF349972),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Đăng nhập',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
