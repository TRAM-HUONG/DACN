import 'package:flutter/material.dart';

import '../auth/auth_session.dart';
import '../layout/layout.dart';

class PdtHomePage extends StatelessWidget {
  const PdtHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final session = AuthSession.instance;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final items = [
      (
        title: 'Cấp tài khoản & Reset mật khẩu',
        subtitle: 'Tạo tài khoản Sinh viên, Phụ huynh, Giảng viên, CVHT; khóa/mở và đặt lại mật khẩu',
        icon: Icons.manage_accounts_rounded,
        route: '/pdt/tai-khoan',
      ),
      (
        title: 'Quản lý Học kỳ & Trọng số môn học',
        subtitle: 'Mở/đóng học kỳ và cấu hình tỷ lệ điểm Giữa kỳ / Cuối kỳ theo từng kỳ',
        icon: Icons.tune_rounded,
        route: '/pdt/hoc-ky-trong-so',
      ),
      (
        title: 'Mở Lớp học phần & Phân công giảng dạy',
        subtitle: 'Tạo lớp học phần, xếp phòng học, lịch học và gán giảng viên phụ trách',
        icon: Icons.class_rounded,
        route: '/pdt/lop-hoc-phan',
      ),
      (
        title: 'Danh mục Đào tạo & Chương trình khung',
        subtitle: 'Quản lý Khoa, Ngành, Lớp hành chính (gán CVHT), Môn học và Chương trình khung',
        icon: Icons.account_tree_rounded,
        route: '/pdt/danh-muc',
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.admin_panel_settings_rounded,
                    color: colors.primary,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        session.fullName ?? 'Phòng Đào Tạo',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Mã cán bộ: ${session.userCode ?? 'ND_PDT01'} • Quản trị đào tạo & tài khoản',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurface.withValues(alpha: 0.75),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        for (final item in items)
          HomeMenuButton(
            title: item.title,
            subtitle: item.subtitle,
            icon: item.icon,
            onTap: () => Navigator.pushNamed(context, item.route),
          ),
      ],
    );
  }
}

class PdtComingSoonPage extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;

  const PdtComingSoonPage({
    super.key,
    this.title = 'Chức năng Phòng Đào Tạo',
    this.description = 'Chức năng đang được hoàn thiện.',
    this.icon = Icons.admin_panel_settings_rounded,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return AppLayout(
      title: title,
      currentIndex: 0,
      body: Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 42, color: colors.primary),
                const SizedBox(height: 12),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.onSurface.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
