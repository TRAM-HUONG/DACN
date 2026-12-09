import 'package:flutter/material.dart';

import '../auth/auth_session.dart';
import '../covanhoctap/advisor_home_page.dart';
import '../giangvien/diem_danh_page.dart';
import '../layout/layout.dart';
import '../phongdaotao/pdt_home_page.dart';
import '../phuhuynh/parent_home_page.dart';
import 'student_home_page.dart';

class GioiThieuItem {
  final String tieuDe;
  final String noiDung;

  const GioiThieuItem({required this.tieuDe, required this.noiDung});
}

class GioiThieuData {
  final String tieuDeTrang;
  final String tenTruong;
  final String moTaTongQuan;
  final String diaChi;
  final List<GioiThieuItem> danhSachMuc;

  const GioiThieuData({
    required this.tieuDeTrang,
    required this.tenTruong,
    required this.moTaTongQuan,
    required this.diaChi,
    required this.danhSachMuc,
  });
}

class TrangChu extends StatelessWidget {
  final String title;
  final GioiThieuData? data;

  const TrangChu({super.key, this.title = 'Trang chủ', this.data});

  static const GioiThieuData defaultData = GioiThieuData(
    tieuDeTrang: 'Giới thiệu nhà trường & Hệ thống',
    tenTruong: 'Trường Đại học',
    moTaTongQuan: 'Hệ thống cảnh báo và hỗ trợ học tập đa nền tảng phục vụ Quản trị viên, Giảng viên, Sinh viên và Phụ huynh.',
    diaChi: '236B Lê Văn Sỹ, Phường Tân Sơn Hòa, TP. Hồ Chí Minh',
    danhSachMuc: [
      GioiThieuItem(
        tieuDe: 'Đào tạo theo hệ thống tín chỉ',
        noiDung: 'Hỗ trợ theo dõi tiến độ tích lũy tín chỉ, tính và dự báo điểm GPA/CPA theo quy chế đào tạo.',
      ),
      GioiThieuItem(
        tieuDe: 'Cảnh báo & Hỗ trợ học tập sớm',
        noiDung: 'Nhận diện sớm nguy cơ sa sút học tập, nợ môn, điểm danh và kết nối giữa sinh viên, giảng viên, cố vấn học tập và phụ huynh.',
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final session = AuthSession.instance;
    final info = data ?? defaultData;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final menuButtons = [
      (
        title: 'Tra cứu ngành của trường',
        subtitle: 'Tìm kiếm thông tin các ngành và mã ngành đào tạo',
        icon: Icons.search,
        route: '/tra-cuu-nganh',
      ),
    ];

    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final isStudentLoggedIn = session.isLoggedIn && session.isStudent;
        final isParentLoggedIn = session.isLoggedIn && session.isParent;
        final isPdtLoggedIn = session.isLoggedIn && session.isAcademicOffice;
        final isAdvisorLoggedIn = session.isLoggedIn && session.isAdvisor;
        final isLecturerLoggedIn = session.isLoggedIn && session.isLecturer;

        final pageTitle = isStudentLoggedIn
            ? 'Trang sinh viên'
            : (isParentLoggedIn
                  ? 'Trang phụ huynh'
                  : (isPdtLoggedIn
                        ? 'Phòng Đào Tạo'
                        : (isAdvisorLoggedIn
                              ? 'Cố vấn học tập'
                              : (isLecturerLoggedIn
                                    ? 'Giảng viên bộ môn'
                                    : title))));

        final pageBody = isStudentLoggedIn
            ? const StudentHomePage()
            : (isParentLoggedIn
                  ? const ParentHomePage()
                  : (isPdtLoggedIn
                        ? const PdtHomePage()
                        : (isAdvisorLoggedIn
                              ? const AdvisorHomePage()
                              : (isLecturerLoggedIn
                                    ? const DiemDanhPage()
                                    : ListView(
                                        padding: const EdgeInsets.fromLTRB(
                                          4,
                                          14,
                                          4,
                                          24,
                                        ),
                                        children: [
                                          Card(
                                            child: Padding(
                                              padding: const EdgeInsets.all(14),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    info.tieuDeTrang,
                                                    style: theme
                                                        .textTheme
                                                        .labelLarge
                                                        ?.copyWith(
                                                          color: colors.primary,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Text(
                                                    info.tenTruong,
                                                    style: theme
                                                        .textTheme
                                                        .titleLarge
                                                        ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                  ),
                                                  const SizedBox(height: 12),
                                                  Text(
                                                    info.moTaTongQuan,
                                                    style: const TextStyle(
                                                      height: 1.4,
                                                    ),
                                                  ),
                                                  for (final muc
                                                      in info.danhSachMuc) ...[
                                                    const Divider(height: 22),
                                                    Text(
                                                      muc.tieuDe,
                                                      style: theme
                                                          .textTheme
                                                          .titleMedium
                                                          ?.copyWith(
                                                            fontWeight:
                                                                FontWeight.bold,
                                                          ),
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                      muc.noiDung,
                                                      style: const TextStyle(
                                                        height: 1.4,
                                                      ),
                                                    ),
                                                  ],
                                                  const Divider(height: 22),
                                                  Row(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Icon(
                                                        Icons
                                                            .location_on_outlined,
                                                        color: colors.primary,
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Expanded(
                                                        child: Text(
                                                          info.diaChi,
                                                          style:
                                                              const TextStyle(
                                                                height: 1.35,
                                                              ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 14),
                                          for (final item in menuButtons) ...[
                                            HomeMenuButton(
                                              title: item.title,
                                              subtitle: item.subtitle,
                                              icon: item.icon,
                                              onTap: () => Navigator.pushNamed(
                                                context,
                                                item.route,
                                              ),
                                            ),
                                            const SizedBox(height: 10),
                                          ],
                                        ],
                                      )))));

        return AppLayout(title: pageTitle, currentIndex: 0, body: pageBody);
      },
    );
  }
}
