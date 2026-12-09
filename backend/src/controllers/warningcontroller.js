const warningRepository = require('../repositories/warningrepository');
const WarningModel = require('../models/warningmodel');

class WarningController {
  async getStudentWarningsOverview(req, res) {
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

      const [rawWarnings, rawResults, semesters] = await Promise.all([
        warningRepository.getWarningsByStudent(maSinhVien, maHocKy),
        warningRepository.getCourseResultsByStudent(maSinhVien, maHocKy),
        warningRepository.getStudentSemesters(maSinhVien),
      ]);

      const allWarnings = rawWarnings
        .map((r) => WarningModel.toWarningItem(r))
        .filter(Boolean);

      const courseRisks = rawResults
        .map((r) => WarningModel.toCourseRiskItem(r))
        .filter(Boolean);

      const courseAlerts = allWarnings.filter((w) => w.loaiCanhBao === 'HocPhan');
      const advisorLetters = allWarnings.filter(
        (w) => w.loaiCanhBao === 'ThuCoVanHocTap'
      );
      const studentAffairsAlerts = allWarnings.filter(
        (w) =>
          w.loaiCanhBao === 'CongTacSinhVien' || w.loaiCanhBao === 'NgoaiHocVu'
      );

      return res.status(200).json({
        success: true,
        maSinhVien,
        maHocKy,
        semesters,
        summary: {
          courseRiskCount: courseRisks.length,
          courseAlertCount: courseAlerts.length,
          advisorLetterCount: advisorLetters.length,
          studentAffairsCount: studentAffairsAlerts.length,
          unreadCount: allWarnings.filter((w) => !w.daDoc).length,
          unhandledCount: allWarnings.filter((w) => !w.daXuLy).length,
        },
        courseRisks,
        courseAlerts,
        advisorLetters,
        studentAffairsAlerts,
      });
    } catch (error) {
      console.error('Lỗi lấy dữ liệu cảnh báo học phần:', error);
      return res.status(500).json({
        success: false,
        message: 'Lỗi hệ thống khi truy vấn cảnh báo học tập.',
      });
    }
  }

  async markWarningStatus(req, res) {
    try {
      const maCanhBao = Number(req.params.maCanhBao);
      const maSinhVien = (req.body.maSinhVien || req.query.maSinhVien || '').trim();
      const daDoc = typeof req.body.daDoc === 'boolean' ? req.body.daDoc : undefined;
      const daXuLy =
        typeof req.body.daXuLy === 'boolean' ? req.body.daXuLy : undefined;

      if (!Number.isInteger(maCanhBao) || maCanhBao <= 0 || !maSinhVien) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu hoặc sai mã cảnh báo / mã sinh viên.',
        });
      }

      const updated = await warningRepository.updateWarningStatus(
        maCanhBao,
        maSinhVien,
        { daDoc, daXuLy }
      );

      if (!updated) {
        return res.status(404).json({
          success: false,
          message: 'Không tìm thấy bản ghi cảnh báo.',
        });
      }

      return res.status(200).json({
        success: true,
        data: WarningModel.toWarningItem(updated),
      });
    } catch (error) {
      console.error('Lỗi cập nhật trạng thái cảnh báo:', error);
      return res.status(500).json({
        success: false,
        message: 'Lỗi hệ thống khi cập nhật trạng thái cảnh báo.',
      });
    }
  }
}

module.exports = new WarningController();