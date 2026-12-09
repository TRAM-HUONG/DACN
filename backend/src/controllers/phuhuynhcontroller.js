const phuHuynhRepository = require('../repositories/phuhuynhrepository');
const PhuHuynhModel = require('../models/phuhuynhmodel');

function extractSemesterTag(rawContent) {
  const text = String(rawContent || '');
  const match = text.match(/^\[HK:([A-Za-z0-9_-]+)\]\s*/);
  if (match) {
    return {
      maHocKy: match[1].trim(),
      cleanContent: text.slice(match[0].length),
    };
  }
  return {
    maHocKy: null,
    cleanContent: text,
  };
}

function filterBySemester(items, maHocKy) {
  const list = Array.isArray(items) ? items : [];
  if (!list.length) return [];
  if (maHocKy) {
    const matched = list.filter(
      (item) =>
        String(item.MaHocKy || '').trim().toLowerCase() ===
        String(maHocKy).trim().toLowerCase()
    );
    if (matched.length) return matched;
  }
  const latestSem = String(list[0].MaHocKy || '').trim();
  if (!latestSem) return list;
  return list.filter((item) => String(item.MaHocKy || '').trim() === latestSem);
}

function enrichAttendanceRow(row) {
  const status = String(row.TrangThaiChuyenCan || 'BinhThuong').trim();
  const vangKp = Number(row.SoBuoiVangKhongPhep || 0);
  const vangCp = Number(row.SoBuoiVangCoPhep || 0);
  const tongNghi = Number(row.TongBuoiNghi ?? vangKp + vangCp);
  const diTre = Number(row.SoBuoiDiTre || 0);
  const tongBuoi = Number(row.TongSoBuoi || 0);

  let trangThaiText = 'BÌNH THƯỜNG';
  let lyDoTinhTrang = 'Chuyên cần bình thường, chưa có cảnh báo.';

  if (status === 'CamThi') {
    trangThaiText = 'BỊ CẤM THI';
    const reasons = [];
    if (vangKp >= 2) reasons.push(`vắng không phép ${vangKp} buổi`);
    if (tongNghi >= 3) reasons.push(`tổng nghỉ ${tongNghi} buổi`);
    if (tongBuoi > 0 && (tongNghi * 100) / tongBuoi >= 30) {
      reasons.push(`nghỉ ${tongNghi}/${tongBuoi} buổi (>= 30%)`);
    }
    lyDoTinhTrang = reasons.length
      ? `Xác nhận: BỊ CẤM THI do ${reasons.join(', ')}.`
      : 'Xác nhận: BỊ CẤM THI do vi phạm quy chế chuyên cần.';
  } else if (status === 'CanhBaoNghiNhieu') {
    trangThaiText = 'NGHỈ NHIỀU (CẢNH BÁO)';
    const reasons = [];
    if (tongNghi >= 1) {
      reasons.push(`nghỉ ${tongNghi} buổi (KP: ${vangKp}, CP: ${vangCp})`);
    }
    if (diTre >= 2) reasons.push(`đi trễ ${diTre} buổi`);
    lyDoTinhTrang = reasons.length
      ? `Xác nhận: Cảnh báo ${reasons.join(', ')}.`
      : 'Xác nhận: Cần lưu ý chuyên cần môn học.';
  }

  return {
    ...row,
    TrangThaiText: trangThaiText,
    LyDoTinhTrang: lyDoTinhTrang,
    BiCamThi: status === 'CamThi',
  };
}

function attachPayloadByType(
  notice,
  { schedule = [], lecturers = [], advisor = null, attendance = [] }
) {
  const { maHocKy, cleanContent } = extractSemesterTag(notice.NoiDung);
  const rawType = String(notice.LoaiThongBao || '').trim();
  const type =
    rawType === 'DanhSachGiangVienCvht' ? 'GiangVienCvht' : rawType;

  const semSchedule = filterBySemester(schedule, maHocKy);
  const semLecturers = filterBySemester(lecturers, maHocKy);
  const semAttendance = filterBySemester(attendance, maHocKy).map(
    enrichAttendanceRow
  );

  if (type === 'ThoiKhoaBieu') {
    return {
      ...notice,
      NoiDung: cleanContent,
      MaHocKy: maHocKy,
      LoaiThongBao: type,
      DaDoc: Boolean(notice.DaDoc),
      thoiKhoaBieu: semSchedule,
      danhSachGiangVien: [],
      coVanHocTap: null,
      diemDanh: [],
      monCamThi: [],
      canhBaoNghiNhieu: [],
    };
  }

  if (type === 'GiangVienCvht') {
    return {
      ...notice,
      NoiDung: cleanContent,
      MaHocKy: maHocKy,
      LoaiThongBao: type,
      DaDoc: Boolean(notice.DaDoc),
      thoiKhoaBieu: semSchedule,
      danhSachGiangVien: semLecturers,
      coVanHocTap: advisor,
      diemDanh: [],
      monCamThi: [],
      canhBaoNghiNhieu: [],
    };
  }

  if (type === 'DiemDanhCamThi') {
    const monCamThi = semAttendance.filter((x) => x.BiCamThi);
    const canhBaoNghiNhieu = semAttendance.filter(
      (x) => x.TrangThaiChuyenCan !== 'BinhThuong'
    );

    let noiDungHienThi = cleanContent;
    if (monCamThi.length > 0 && !cleanContent.includes('CẤM THI')) {
      const dsCamThi = monCamThi
        .map((m) => `${m.MaMonHoc} - ${m.TenMonHoc}`)
        .join(', ');
      noiDungHienThi = `${cleanContent}\n\n[Xác nhận tình trạng] BỊ CẤM THI các môn: ${dsCamThi}.`;
    }

    return {
      ...notice,
      NoiDung: noiDungHienThi,
      MaHocKy: maHocKy,
      LoaiThongBao: type,
      DaDoc: Boolean(notice.DaDoc),
      thoiKhoaBieu: [],
      danhSachGiangVien: [],
      coVanHocTap: null,
      diemDanh: semAttendance,
      monCamThi,
      canhBaoNghiNhieu,
    };
  }

  return {
    ...notice,
    NoiDung: cleanContent,
    MaHocKy: maHocKy,
    LoaiThongBao: type,
    DaDoc: Boolean(notice.DaDoc),
    thoiKhoaBieu: [],
    danhSachGiangVien: [],
    coVanHocTap: null,
    diemDanh: [],
    monCamThi: [],
    canhBaoNghiNhieu: [],
  };
}

class PhuHuynhController {
  async getDashboard(req, res) {
    try {
      const rawKey = (req.params.maPhuHuynh || '').trim();
      const requestedMssv = (req.query.maSinhVien || '').trim();

      if (!rawKey) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu mã phụ huynh.',
        });
      }

      const maPhuHuynh = await phuHuynhRepository.resolveParentId(rawKey);
      const rawChildren =
        await phuHuynhRepository.getChildrenWithAdvisor(maPhuHuynh);
      const children = rawChildren.map(PhuHuynhModel.toStudentProfile);

      if (!children.length) {
        return res.status(404).json({
          success: false,
          message:
            'Tài khoản phụ huynh chưa được liên kết với sinh viên nào.',
        });
      }

      const activeStudent =
        children.find((c) => c.MaSinhVien === requestedMssv) || children[0];

      const [
        semesters,
        grades,
        schedule,
        rawAttendance,
        rawWarnings,
        rawNotices,
      ] = await Promise.all([
        phuHuynhRepository.getSemestersByStudent(activeStudent.MaSinhVien),
        phuHuynhRepository.getGradesByStudent(activeStudent.MaSinhVien),
        phuHuynhRepository.getScheduleByStudent(activeStudent.MaSinhVien),
        phuHuynhRepository.getAttendanceSummaryByStudent(
          activeStudent.MaSinhVien
        ),
        phuHuynhRepository.getWarningsForParent(
          maPhuHuynh,
          activeStudent.MaSinhVien
        ),
        phuHuynhRepository.getSchoolNoticesForParent(
          maPhuHuynh,
          activeStudent.MaLopHanhChinh,
          activeStudent.MaSinhVien
        ),
      ]);

      const attendance = (rawAttendance || []).map(enrichAttendanceRow);

      const lecturers = (schedule || [])
        .filter((item) => item.TenGiangVien || item.MaGiangVien)
        .map((item) => ({
          MaHocKy: item.MaHocKy,
          MaGiangVien: item.MaGiangVien,
          HoTen: item.TenGiangVien || 'Chưa phân công',
          Email: item.EmailGiangVien || '-',
          SoDienThoai: item.SdtGiangVien || '-',
          MaMonHoc: item.MaMonHoc,
          TenMonHoc: item.TenMonHoc,
          TenNhom: item.TenNhom,
          LichHoc: item.LichHoc,
        }));

      const advisor = activeStudent.TenCoVanHocTap
        ? {
            MaCoVanHocTap: activeStudent.MaCoVanHocTap,
            HoTen: activeStudent.TenCoVanHocTap,
            Email: activeStudent.EmailCoVanHocTap || '-',
            SoDienThoai: activeStudent.SdtCoVanHocTap || '-',
          }
        : null;

      const notices = (rawNotices || []).map((n) =>
        attachPayloadByType(n, {
          schedule,
          lecturers,
          advisor,
          attendance,
        })
      );

      return res.status(200).json({
        success: true,
        maPhuHuynh,
        children,
        activeStudent,
        semesters,
        grades,
        schedule,
        attendance,
        warnings: rawWarnings,
        notices,
      });
    } catch (error) {
      console.error('Lỗi lấy trang chủ phụ huynh:', error);
      return res.status(500).json({
        success: false,
        message: 'Lỗi hệ thống khi tải dữ liệu phụ huynh.',
      });
    }
  }

  async replyWarning(req, res) {
    try {
      const rawKey = (req.params.maPhuHuynh || '').trim();
      const maCanhBao = Number(req.params.maCanhBao);
      const maSinhVien = (
        req.body.MaSinhVien ||
        req.body.maSinhVien ||
        ''
      ).trim();
      const phanHoi = (
        req.body.PhanHoiPhuHuynh ||
        req.body.phanHoi ||
        ''
      ).trim();

      if (!rawKey || !maCanhBao || !maSinhVien) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu thông tin xác nhận cảnh báo.',
        });
      }

      const maPhuHuynh = await phuHuynhRepository.resolveParentId(rawKey);
      await phuHuynhRepository.replyWarning({
        maCanhBao,
        maPhuHuynh,
        maSinhVien,
        phanHoi,
      });

      return res.status(200).json({
        success: true,
        message: 'Đã cập nhật phản hồi cảnh báo của phụ huynh.',
      });
    } catch (error) {
      console.error('Lỗi phản hồi cảnh báo:', error);
      return res.status(500).json({
        success: false,
        message: 'Không thể lưu phản hồi cảnh báo.',
      });
    }
  }

  async replyNotice(req, res) {
    try {
      const rawKey = (req.params.maPhuHuynh || '').trim();
      const maThongBao = Number(req.params.maThongBao);
      const maSinhVien = (
        req.body.MaSinhVien ||
        req.body.maSinhVien ||
        ''
      ).trim();
      const noiDungPhanHoi = (
        req.body.NoiDungPhanHoi ||
        req.body.noiDungPhanHoi ||
        ''
      ).trim();

      if (!rawKey || !maThongBao) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu thông tin thông báo.',
        });
      }

      const maPhuHuynh = await phuHuynhRepository.resolveParentId(rawKey);
      await phuHuynhRepository.replyNotice({
        maThongBao,
        maPhuHuynh,
        maSinhVien,
        noiDungPhanHoi,
      });

      return res.status(200).json({
        success: true,
        message: 'Đã gửi phản hồi thông báo nhà trường.',
      });
    } catch (error) {
      console.error('Lỗi phản hồi thông báo:', error);
      return res.status(500).json({
        success: false,
        message: 'Không thể lưu phản hồi thông báo.',
      });
    }
  }
}

module.exports = new PhuHuynhController();