const repo = require('../repositories/hockytrongsorepository');
const HocKyTrongSoModel = require('../models/hockytrongsomodel');

class HocKyTrongSoController {
  async overview(req, res, next) {
    try {
      const {
        maNganh = '',
        maLopHanhChinh = '',
        maHocKy = '',
        search = '',
      } = req.query;
      const data = await repo.getOverview({
        maNganh,
        maLopHanhChinh,
        maHocKy,
        search,
      });
      return res.status(200).json({
        success: true,
        data,
      });
    } catch (err) {
      next(err);
    }
  }

  async saveSemester(req, res, next) {
    try {
      const check = HocKyTrongSoModel.normalizeSemester(req.body);
      if (!check.isValid) {
        return res.status(400).json({
          success: false,
          message: check.errors.join(' '),
          errors: check.errors,
        });
      }

      await repo.saveSemester(check.data);
      return res.status(200).json({
        success: true,
        message: 'Đã lưu thông tin học kỳ thành công.',
      });
    } catch (err) {
      next(err);
    }
  }

  async setActiveSemester(req, res, next) {
    try {
      const { maHocKy } = req.params;
      if (!maHocKy || !maHocKy.trim()) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu mã học kỳ.',
        });
      }

      const ok = await repo.setActiveSemester(maHocKy.trim());
      if (!ok) {
        return res.status(404).json({
          success: false,
          message: 'Không tìm thấy học kỳ.',
        });
      }

      return res.status(200).json({
        success: true,
        message: 'Đã đặt làm học kỳ hiện hành.',
      });
    } catch (err) {
      next(err);
    }
  }

  async saveWeight(req, res, next) {
    try {
      const check = HocKyTrongSoModel.normalizeWeight(req.body);
      if (!check.isValid) {
        return res.status(400).json({
          success: false,
          message: check.errors.join(' '),
          errors: check.errors,
        });
      }

      const result = await repo.saveWeightConfig(check.data);
      return res.status(result.status).json({
        success: result.ok,
        message: result.message,
      });
    } catch (err) {
      next(err);
    }
  }

  async deleteWeight(req, res, next) {
    try {
      const maTrongSo = Number(req.params.maTrongSo);
      if (!maTrongSo) {
        return res.status(400).json({
          success: false,
          message: 'Mã cấu hình trọng số không hợp lệ.',
        });
      }

      const result = await repo.deleteWeightConfig(maTrongSo);
      return res.status(result.status).json({
        success: result.ok,
        message: result.message,
      });
    } catch (err) {
      next(err);
    }
  }

  async assignAdvisor(req, res, next) {
    try {
      const { maLopHanhChinh } = req.params;
      if (!maLopHanhChinh || !maLopHanhChinh.trim()) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu mã lớp hành chính.',
        });
      }

      const maCoVanHocTap = (
        req.body.maCoVanHocTap ||
        req.body.MaCoVanHocTap ||
        ''
      ).trim();
      const maHocKy = (req.body.maHocKy || req.body.MaHocKy || '').trim();

      const result = await repo.assignClassAdvisor(
        maLopHanhChinh.trim(),
        maCoVanHocTap,
        maHocKy
      );
      return res.status(result.status).json({
        success: result.ok,
        message: result.message,
      });
    } catch (err) {
      next(err);
    }
  }

  async assignLecturer(req, res, next) {
    try {
      const maLopHocPhan = (
        req.params.maLopHocPhan ||
        req.body.maLopHocPhan ||
        req.body.MaLopHocPhan ||
        ''
      ).trim();

      if (!maLopHocPhan) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu mã lớp học phần.',
        });
      }

      const maGiangVien = (
        req.body.maGiangVien ||
        req.body.MaGiangVien ||
        ''
      ).trim();
      const phongHoc = (req.body.phongHoc || req.body.PhongHoc || '').trim();

      const result = await repo.assignCourseSectionLecturer(
        maLopHocPhan,
        maGiangVien,
        phongHoc
      );
      return res.status(result.status).json({
        success: result.ok,
        message: result.message,
      });
    } catch (err) {
      next(err);
    }
  }

  async createSchedule(req, res, next) {
    try {
      const check = HocKyTrongSoModel.normalizeScheduleSlot(req.body);
      if (!check.isValid) {
        return res.status(400).json({
          success: false,
          message: check.errors.join(' '),
          errors: check.errors,
        });
      }

      const payload = Object.assign({}, check.data, {
        maLich: req.body.maLich || req.body.MaLich || 0,
      });
      const result = await repo.saveScheduleSlot(payload);
      return res.status(result.status).json({
        success: result.ok,
        message: result.message,
      });
    } catch (err) {
      next(err);
    }
  }

  async updateSchedule(req, res, next) {
    try {
      const maLich = Number(req.params.maLich);
      if (!maLich) {
        return res.status(400).json({
          success: false,
          message: 'Mã lịch học phần không hợp lệ.',
        });
      }

      const check = HocKyTrongSoModel.normalizeScheduleSlot(req.body);
      if (!check.isValid) {
        return res.status(400).json({
          success: false,
          message: check.errors.join(' '),
          errors: check.errors,
        });
      }

      const payload = Object.assign({}, check.data, { maLich });
      const result = await repo.saveScheduleSlot(payload);
      return res.status(result.status).json({
        success: result.ok,
        message: result.message,
      });
    } catch (err) {
      next(err);
    }
  }

  async deleteSchedule(req, res, next) {
    try {
      const maLich = Number(req.params.maLich);
      if (!maLich) {
        return res.status(400).json({
          success: false,
          message: 'Mã lịch học phần không hợp lệ.',
        });
      }

      const result = await repo.deleteScheduleSlot(maLich);
      return res.status(result.status).json({
        success: result.ok,
        message: result.message,
      });
    } catch (err) {
      next(err);
    }
  }
}

module.exports = new HocKyTrongSoController();