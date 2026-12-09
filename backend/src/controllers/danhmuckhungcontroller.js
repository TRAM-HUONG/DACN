const repo = require('../repositories/danhmuckhungrepository');
const DanhMucKhungModel = require('../models/danhmuckhungmodel');

class DanhMucKhungController {
  async overview(req, res, next) {
    try {
      const { maNganh = '', maKhoa = '', search = '' } = req.query;
      const data = await repo.getOverview({ maNganh, maKhoa, search });
      return res.status(200).json({
        success: true,
        data,
      });
    } catch (err) {
      next(err);
    }
  }

  async saveDepartment(req, res, next) {
    try {
      const check = DanhMucKhungModel.normalizeDepartment(req.body);
      if (!check.isValid) {
        return res.status(400).json({
          success: false,
          message: check.errors.join(' '),
          errors: check.errors,
        });
      }
      const result = await repo.saveDepartment(check.data);
      return res.status(result.status).json({
        success: result.ok,
        message: result.message,
      });
    } catch (err) {
      next(err);
    }
  }

  async deleteDepartment(req, res, next) {
    try {
      const { maKhoa } = req.params;
      if (!maKhoa || !maKhoa.trim()) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu mã khoa.',
        });
      }
      const result = await repo.deleteDepartment(maKhoa.trim());
      return res.status(result.status).json({
        success: result.ok,
        message: result.message,
      });
    } catch (err) {
      next(err);
    }
  }

  async saveMajor(req, res, next) {
    try {
      const check = DanhMucKhungModel.normalizeMajor(req.body);
      if (!check.isValid) {
        return res.status(400).json({
          success: false,
          message: check.errors.join(' '),
          errors: check.errors,
        });
      }
      const result = await repo.saveMajor(check.data);
      return res.status(result.status).json({
        success: result.ok,
        message: result.message,
      });
    } catch (err) {
      next(err);
    }
  }

  async saveSubject(req, res, next) {
    try {
      const check = DanhMucKhungModel.normalizeSubject(req.body);
      if (!check.isValid) {
        return res.status(400).json({
          success: false,
          message: check.errors.join(' '),
          errors: check.errors,
        });
      }
      const result = await repo.saveSubject(check.data);
      return res.status(result.status).json({
        success: result.ok,
        message: result.message,
      });
    } catch (err) {
      next(err);
    }
  }

  async deleteSubject(req, res, next) {
    try {
      const { maMonHoc } = req.params;
      if (!maMonHoc || !maMonHoc.trim()) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu mã học phần.',
        });
      }
      const result = await repo.deleteSubject(maMonHoc.trim());
      return res.status(result.status).json({
        success: result.ok,
        message: result.message,
      });
    } catch (err) {
      next(err);
    }
  }

  async saveCurriculumItem(req, res, next) {
    try {
      const check = DanhMucKhungModel.normalizeCurriculumItem(req.body);
      if (!check.isValid) {
        return res.status(400).json({
          success: false,
          message: check.errors.join(' '),
          errors: check.errors,
        });
      }
      const result = await repo.saveCurriculumItem(check.data);
      return res.status(result.status).json({
        success: result.ok,
        message: result.message,
      });
    } catch (err) {
      next(err);
    }
  }

  async deleteCurriculumItem(req, res, next) {
    try {
      const id = Number(req.params.maChuongTrinhKhung);
      if (!id) {
        return res.status(400).json({
          success: false,
          message: 'Mã khung chương trình không hợp lệ.',
        });
      }
      const result = await repo.deleteCurriculumItem(id);
      return res.status(result.status).json({
        success: result.ok,
        message: result.message,
      });
    } catch (err) {
      next(err);
    }
  }
}

module.exports = new DanhMucKhungController();