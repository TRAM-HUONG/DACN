import 'package:flutter/material.dart';

import '../auth/auth_session.dart';

class AppTheme {
  static ThemeData get theme {
    const mintPrimary = Color(0xFF1F7A5C);
    const mintAccent = Color(0xFF2E9E78);
    const mintBg = Color(0xFFF2F9F5);
    const mintSurface = Color(0xFFFCFDFC);
    const mintBorder = Color(0xFFC6E3D5);
    const forestText = Color(0xFF0F382A);

    final colorScheme = ColorScheme.fromSeed(
      seedColor: mintPrimary,
      primary: mintPrimary,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFD0EFE0),
      onPrimaryContainer: forestText,
      secondary: mintAccent,
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFFDDF3E8),
      onSecondaryContainer: forestText,
      surface: mintSurface,
      onSurface: forestText,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: mintBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF134836),
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 2,
        shadowColor: Color(0x2609261C),
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: mintSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: mintBorder),
        ),
      ),
    );
  }
}

class HomeMenuButton extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const HomeMenuButton({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFC6E3D5)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        hoverColor: const Color(0xFFE7F5EE),
        splashColor: const Color(0xFFD0EFE0),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFD6F0E3), Color(0xFFBBE5D1)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF9FD4BC)),
                ),
                child: Icon(icon, color: colorScheme.primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.35,
                        color: colorScheme.onSurface.withValues(alpha: 0.76),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                color: colorScheme.primary,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AppLayout extends StatelessWidget {
  final String title;
  final int currentIndex;
  final ValueChanged<int>? onNavTap;
  final bool useGlobalNav;
  final Widget body;
  final VoidCallback? onLoginTap;
  final String address;
  final String phone;

  const AppLayout({
    super.key,
    required this.title,
    required this.currentIndex,
    this.onNavTap,
    this.useGlobalNav = true,
    required this.body,
    this.onLoginTap,
    this.address = 'Địa chỉ: 123 Nguyễn Văn Cừ, Quận 5, TP. Hồ Chí Minh',
    this.phone = 'Điện thoại liên hệ: (028) 1234 5678',
  });

  List<String> _routesForSession(AuthSession session) {
    if (session.isAcademicOffice) {
      return const [
        '/',
        '/pdt/tai-khoan',
        '/pdt/hoc-ky-trong-so',
        '/pdt/danh-muc-khung',
        '/pdt/thong-bao',
      ];
    }
    if (session.isAdvisor) {
      return const ['/co-van/lop-va-canh-bao'];
    }
    if (session.isLecturer) {
      return const ['/giang-vien/diem-danh', '/giang-vien/cham-diem'];
    }
    if (session.isParent) {
      return const [
        '/',
        '/phu-huynh/canh-bao',
        '/phu-huynh/thong-bao',
        '/tra-cuu-nganh',
      ];
    }
    if (session.isStudent) {
      return const [
        '/',
        '/tra-cuu-nganh',
        '/mo-phong',
        '/thoi-khoa-bieu',
        '/don-nghi-hoc',
        '/ke-hoach-hoc-tap',
        '/thong-bao',
      ];
    }
    return const ['/', '/tra-cuu-nganh'];
  }

  void _handleGlobalNav(BuildContext context, AuthSession session, int index) {
    final routes = _routesForSession(session);
    if (index < 0 || index >= routes.length) return;

    final target = routes[index];
    final currentRoute = ModalRoute.of(context)?.settings.name;

    if (target == '/') {
      Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
      return;
    }

    if (currentRoute == target) return;

    Navigator.of(context)
        .pushNamedAndRemoveUntil(target, (route) => route.isFirst);
  }

  List<NavigationDestination> _buildDestinations(AuthSession session) {
    if (session.isAcademicOffice) {
      return const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: 'Trang chủ',
        ),
        NavigationDestination(
          icon: Icon(Icons.manage_accounts_outlined),
          selectedIcon: Icon(Icons.manage_accounts_rounded),
          label: 'Tài khoản & MK',
        ),
        NavigationDestination(
          icon: Icon(Icons.tune_outlined),
          selectedIcon: Icon(Icons.tune_rounded),
          label: 'Học kỳ & Trọng số',
        ),
        NavigationDestination(
          icon: Icon(Icons.account_tree_outlined),
          selectedIcon: Icon(Icons.account_tree_rounded),
          label: 'Danh mục & CTK',
        ),
        NavigationDestination(
          icon: Icon(Icons.campaign_outlined),
          selectedIcon: Icon(Icons.campaign_rounded),
          label: 'Thông báo',
        ),
      ];
    }

    return [
      if (!session.isLecturer && !session.isAdvisor)
        const NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: 'Trang chủ',
        ),
      if (session.isAdvisor) ...[
        const NavigationDestination(
          icon: Icon(Icons.groups_outlined),
          selectedIcon: Icon(Icons.groups_rounded),
          label: 'Lớp & Cảnh báo',
        ),
      ],
      if (session.isLecturer) ...[
        const NavigationDestination(
          icon: Icon(Icons.fact_check_outlined),
          selectedIcon: Icon(Icons.fact_check_rounded),
          label: 'Điểm danh',
        ),
        const NavigationDestination(
          icon: Icon(Icons.grade_outlined),
          selectedIcon: Icon(Icons.grade_rounded),
          label: 'Chấm điểm',
        ),
      ],
      if (session.isParent) ...[
        const NavigationDestination(
          icon: Icon(Icons.warning_amber_outlined),
          selectedIcon: Icon(Icons.warning_amber_rounded),
          label: 'Cảnh báo SV',
        ),
        const NavigationDestination(
          icon: Icon(Icons.campaign_outlined),
          selectedIcon: Icon(Icons.campaign_rounded),
          label: 'Thông báo trường',
        ),
      ],
      if (!session.isAdvisor && !session.isLecturer) ...[
        const NavigationDestination(
          icon: Icon(Icons.search_rounded),
          selectedIcon: Icon(Icons.search_rounded),
          label: 'Tra cứu',
        ),
      ],
      if (session.isStudent) ...[
        const NavigationDestination(
          icon: Icon(Icons.auto_graph_outlined),
          selectedIcon: Icon(Icons.auto_graph_rounded),
          label: 'Mô phỏng',
        ),
        const NavigationDestination(
          icon: Icon(Icons.calendar_month_outlined),
          selectedIcon: Icon(Icons.calendar_month_rounded),
          label: 'Thời khóa biểu',
        ),
        const NavigationDestination(
          icon: Icon(Icons.assignment_late_outlined),
          selectedIcon: Icon(Icons.assignment_late_rounded),
          label: 'Nộp đơn nghỉ học',
        ),
        const NavigationDestination(
          icon: Icon(Icons.event_note_outlined),
          selectedIcon: Icon(Icons.event_note_rounded),
          label: 'Kế hoạch học tập',
        ),
        const NavigationDestination(
          icon: Icon(Icons.notifications_outlined),
          selectedIcon: Icon(Icons.notifications_rounded),
          label: 'Thông báo',
        ),
      ],
    ];
  }

  int _resolveSafeIndex(
    BuildContext context,
    AuthSession session,
    int fallbackIndex,
    int totalLength,
  ) {
    final currentRoute = ModalRoute.of(context)?.settings.name;
    if (currentRoute != null) {
      final routes = _routesForSession(session);
      final matched = routes.indexOf(currentRoute);
      if (matched >= 0 && matched < totalLength) {
        return matched;
      }
    }
    if (fallbackIndex < 0 || fallbackIndex >= totalLength) return 0;
    return fallbackIndex;
  }

  Widget _buildMobileBottomBar(
    BuildContext context,
    List<NavigationDestination> destinations,
    int safeIndex,
    ValueChanged<int> handleTap,
  ) {
    final styledDestinations = destinations.map((d) {
      return NavigationDestination(
        icon: IconTheme(
          data: const IconThemeData(color: Color(0xFFB7E4CF)),
          child: d.icon,
        ),
        selectedIcon: IconTheme(
          data: const IconThemeData(color: Colors.white),
          child: d.selectedIcon ?? d.icon,
        ),
        label: d.label,
      );
    }).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final minBarWidth = styledDestinations.length * 88.0;
        final barWidth = constraints.maxWidth > minBarWidth
            ? constraints.maxWidth
            : minBarWidth;

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: barWidth,
            child: NavigationBar(
              backgroundColor: const Color(0xFF124333),
              indicatorColor: const Color(0xFF287359),
              selectedIndex: safeIndex,
              onDestinationSelected: handleTap,
              destinations: styledDestinations,
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWide = screenWidth >= 800;
    final horizontalPad = screenWidth >= 1024 ? 28.0 : 10.0;
    final session = AuthSession.instance;

    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final destinations = _buildDestinations(session);
        final safeIndex = _resolveSafeIndex(
          context,
          session,
          currentIndex,
          destinations.length,
        );

        void handleTap(int index) {
          if (!useGlobalNav && onNavTap != null) {
            onNavTap!(index);
          } else {
            _handleGlobalNav(context, session, index);
          }
        }

        return Scaffold(
          backgroundColor: const Color(0xFFF2F9F5),
          appBar: AppBar(
            flexibleSpace: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF0E3B2C), Color(0xFF195C46)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                border: Border(
                  bottom: BorderSide(color: Color(0xFF2B7A5E), width: 1),
                ),
              ),
            ),
            titleSpacing: horizontalPad,
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 22,
                  decoration: BoxDecoration(
                    color: const Color(0xFF6EE7B7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              Padding(
                padding: EdgeInsets.only(right: horizontalPad),
                child: session.isLoggedIn
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isWide && session.fullName != null)
                            Container(
                              margin: const EdgeInsets.only(right: 10),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1F664E),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: const Color(0xFF479B7D),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.person_outline_rounded,
                                    size: 16,
                                    color: Color(0xFFA7F3D0),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    session.fullName!,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          FilledButton.tonalIcon(
                            onPressed: () {
                              session.logout();
                              Navigator.of(
                                context,
                              ).pushNamedAndRemoveUntil('/', (route) => false);
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFFDE8E8),
                              foregroundColor: const Color(0xFF9B1C1C),
                              side: const BorderSide(color: Color(0xFFF5B7B7)),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                            ),
                            icon: const Icon(Icons.logout_rounded, size: 17),
                            label: const Text(
                              'Đăng xuất',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      )
                    : FilledButton.tonalIcon(
                        onPressed:
                            onLoginTap ??
                            () {
                              if (ModalRoute.of(context)?.settings.name !=
                                  '/login') {
                                Navigator.pushNamed(context, '/login');
                              }
                            },
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF237358),
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Color(0xFF52B788)),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                        icon: const Icon(
                          Icons.login_rounded,
                          size: 17,
                          color: Color(0xFFA7F3D0),
                        ),
                        label: const Text(
                          'Đăng nhập',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
              ),
            ],
          ),
          body: Column(
            children: [
              if (isWide) ...[
                Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: Color(0xFF144A38),
                    border: Border(
                      bottom: BorderSide(color: Color(0xFF287359)),
                    ),
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPad,
                    vertical: 10,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (int i = 0; i < destinations.length; i++) ...[
                              if (i > 0) const SizedBox(width: 10),
                              _TopNavChip(
                                label: destinations[i].label,
                                icon: safeIndex == i
                                    ? (destinations[i].selectedIcon ??
                                          destinations[i].icon)
                                    : destinations[i].icon,
                                selected: safeIndex == i,
                                onTap: () => handleTap(i),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                      child: body,
                    ),
                  ),
                ),
              ),
              _ContactFooter(
                address: address,
                phone: phone,
                horizontalPadding: horizontalPad,
              ),
            ],
          ),
          bottomNavigationBar: isWide
              ? null
              : _buildMobileBottomBar(
                  context,
                  destinations,
                  safeIndex,
                  handleTap,
                ),
        );
      },
    );
  }
}

class _ContactFooter extends StatelessWidget {
  final String address;
  final String phone;
  final double horizontalPadding;

  const _ContactFooter({
    required this.address,
    required this.phone,
    this.horizontalPadding = 12,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0E3B2C), Color(0xFF16523E)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        border: Border(top: BorderSide(color: Color(0xFF2B7A5E), width: 1.5)),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: 12,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            runAlignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF226951),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF3E9476)),
                    ),
                    child: const Icon(
                      Icons.location_on_outlined,
                      size: 15,
                      color: Color(0xFFA7F3D0),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      address,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFFE6F7EF),
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF226951),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF3E9476)),
                    ),
                    child: const Icon(
                      Icons.phone_outlined,
                      size: 15,
                      color: Color(0xFFA7F3D0),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      phone,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopNavChip extends StatelessWidget {
  final String label;
  final Widget icon;
  final bool selected;
  final VoidCallback onTap;

  const _TopNavChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF349972) : const Color(0xFF1D5E48),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected
                  ? const Color(0xFF86EFAC)
                  : const Color(0xFF347C63),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconTheme(
                data: IconThemeData(
                  size: 18,
                  color: selected ? Colors.white : const Color(0xFFD1FAE5),
                ),
                child: icon,
              ),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? Colors.white : const Color(0xFFE6F7EF),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
