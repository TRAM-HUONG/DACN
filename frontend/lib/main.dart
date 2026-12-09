import 'package:flutter/material.dart';
import 'package:frontend/auth/login_page.dart';
import 'package:frontend/canhbao/canh_bao_hoc_phan_page.dart';
import 'package:frontend/covanhoctap/advisor_home_page.dart';
import 'package:frontend/giangvien/cham_diem_page.dart';
import 'package:frontend/giangvien/diem_danh_page.dart';
import 'package:frontend/kehoach/ke_hoach_hoc_tap_page.dart';
import 'package:frontend/layout/layout.dart';
import 'package:frontend/mophong/mo_phong_page.dart';
import 'package:frontend/nghiphep/don_nghi_hoc_page.dart';
import 'package:frontend/phongdaotao/danh_muc_khung_page.dart';
import 'package:frontend/phongdaotao/hoc_ky_trong_so_page.dart';
import 'package:frontend/phongdaotao/pdt_thong_bao_page.dart';
import 'package:frontend/phongdaotao/tai_khoan_admin_page.dart';
import 'package:frontend/phuhuynh/parent_notices_page.dart';
import 'package:frontend/phuhuynh/parent_warnings_page.dart';
import 'package:frontend/sinhvien/student_notices_page.dart';
import 'package:frontend/thoikhoabieu/thoi_khoa_bieu_page.dart';
import 'package:frontend/tracuu/tra_cuu_nganh_page.dart';
import 'package:frontend/trangchu/trangchu.dart';
import 'package:frontend/vanban/van_ban_page.dart';

import 'mophong/mo_phong_hoc_ky_page.dart';
import 'mophong/mo_phong_tich_luy_page.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Hệ thống cảnh báo học tập',
      theme: AppTheme.theme,
      initialRoute: '/',
      routes: {
        '/': (context) => TrangChu(),
        '/login': (context) => const LoginPage(),
        '/tra-cuu-nganh': (context) => TraCuuNganhPage(),
        '/thoi-khoa-bieu': (context) => const ThoiKhoaBieuPage(),
        '/van-ban-chi-dao': (context) => VanBanPage(),
        '/khung-dao-tao': (context) => TraCuuNganhPage(),
        '/canh-bao-hoc-phan': (context) => const CanhBaoHocPhanPage(),
        '/mo-phong': (context) => const MoPhongPage(),
        '/don-nghi-hoc': (context) => const DonNghiHocPage(),
        '/ke-hoach-hoc-tap': (context) => const KeHoachHocTapPage(),
        '/thong-bao': (context) => const StudentNoticesPage(),

        '/phu-huynh/canh-bao': (context) => const ParentWarningsPage(),
        '/phu-huynh/thong-bao': (context) => const ParentNoticesPage(),
        '/pdt/thong-bao': (context) => const PdtThongBaoPage(),
        '/lien-he': (context) => TrangChu(),
        '/pdt/tai-khoan': (context) => const TaiKhoanAdminPage(),
        '/pdt/hoc-ky-trong-so': (context) => const HocKyTrongSoPage(),
        '/pdt/danh-muc-khung': (context) => const DanhMucKhungPage(),
        '/co-van/lop-va-canh-bao': (context) => const AppLayout(
          title: 'Cố vấn học tập',
          currentIndex: 1,
          body: AdvisorHomePage(),
        ),
        '/giang-vien/diem-danh-cham-diem': (context) => const AppLayout(
          title: 'Điểm danh',
          currentIndex: 1,
          body: DiemDanhPage(),
        ),
        '/giang-vien/diem-danh': (context) => const AppLayout(
          title: 'Điểm danh',
          currentIndex: 1,
          body: DiemDanhPage(),
        ),
        '/giang-vien/cham-diem': (context) => const AppLayout(
          title: 'Chấm điểm',
          currentIndex: 2,
          body: ChamDiemPage(),
        ),
        '/mo-phong/hoc-ky': (context) => const MoPhongHocKyPage(),
        '/mo-phong/tich-luy': (context) => const MoPhongTichLuyPage(),
      },
    );
  }
}
