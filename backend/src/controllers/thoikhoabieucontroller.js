const thoiKhoaBieuRepository = require('../repositories/thoikhoabieurepository');
const ThoiKhoaBieuModel = require('../models/thoikhoabieumodel');

class ThoiKhoaBieuController {
  async layThoiKhoaBieuSinhVien(req, res) {
    try {
      const maSinhVien = (
        req.params.maSinhVien ||
        req.params.mssv ||
        req.query.maSinhVien ||
        ''
      ).trim();
      const maHocKy = (req.query.maHocKy || req.query.hocKy || '').trim() || null;

      if (!maSinhVien) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu mã sinh viên.',
        });
      }

      const [rawSchedule, semesters] = await Promise.all([
        thoiKhoaBieuRepository.getBySinhVien(maSinhVien, maHocKy),
        thoiKhoaBieuRepository.getHocKyBySinhVien(maSinhVien),
      ]);

      const data = ThoiKhoaBieuModel.toList(rawSchedule);

      return res.status(200).json({
        success: true,
        maSinhVien,
        maHocKy,
        semesters,
        data,
      });
    } catch (error) {
      console.error('Lỗi lấy thời khóa biểu:', error);
      return res.status(500).json({
        success: false,
        message: 'Lỗi hệ thống khi truy vấn thời khóa biểu.',
      });
    }
  }
}

module.exports = new ThoiKhoaBieuController();