const sinhVienRepository = require('../repositories/sinhvienrepository');

class SinhVienController {
  async getBangDiemSinhVien(req, res) {
    try {
      const maSinhVien = (req.params.mssv || '').trim();
      if (!maSinhVien) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu mã sinh viên.',
        });
      }

      const student = await sinhVienRepository.getThongTinSinhVien(maSinhVien);
      if (!student) {
        return res.status(404).json({
          success: false,
          message: 'Không tìm thấy sinh viên trong cơ sở dữ liệu.',
        });
      }

      const [semesters, grades, warnings] = await Promise.all([
        sinhVienRepository.getTongKetCacKy(maSinhVien),
        sinhVienRepository.getBangDiemChiTiet(maSinhVien),
        sinhVienRepository.getCanhBaoHocTap(maSinhVien),
      ]);

      const latestCpa = semesters.length > 0 ? semesters[0].DiemCPA : 0;
      const latestTinChiTichLuy =
        semesters.length > 0 ? semesters[0].SoTinChiTichLuy : 0;

      return res.status(200).json({
        success: true,
        student,
        semesters,
        grades,
        warnings,
        summaryAll: {
          diemCPA: latestCpa,
          soTinChiTichLuy: latestTinChiTichLuy,
        },
      });
    } catch (error) {
      console.error('Lỗi truy vấn bảng điểm sinh viên:', error);
      return res.status(500).json({
        success: false,
        message: 'Lỗi máy chủ khi truy vấn dữ liệu bảng điểm.',
      });
    }
  }
}

module.exports = new SinhVienController();