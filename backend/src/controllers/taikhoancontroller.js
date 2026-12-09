const taiKhoanRepo = require('../repositories/taikhoanrepository');
const TaiKhoanModel = require('../models/taikhoanmodel');

class TaiKhoanController {
  async list(req, res, next) {
    try {
      const { search = '', role = '', status = '' } = req.query;
      const [accounts, classes] = await Promise.all([
        taiKhoanRepo.findAll({ search, role, status }),
        taiKhoanRepo.getLopHanhChinhList(),
      ]);

      return res.status(200).json({
        success: true,
        data: accounts,
        classes,
      });
    } catch (err) {
      next(err);
    }
  }

  async create(req, res, next) {
    try {
      const validation = TaiKhoanModel.validateCreate(req.body);
      if (!validation.isValid) {
        return res.status(400).json({
          success: false,
          message: validation.errors.join(' '),
          errors: validation.errors,
        });
      }

      const existed = await taiKhoanRepo.existsByIdOrUsername(
        validation.data.maNguoiDung,
        validation.data.tenDangNhap
      );
      if (existed) {
        return res.status(409).json({
          success: false,
          message: 'Mã người dùng hoặc tên đăng nhập đã tồn tại.',
        });
      }

      const created = await taiKhoanRepo.createAccount(validation.data);
      return res.status(201).json({
        success: true,
        message: 'Cấp tài khoản thành công.',
        data: created,
      });
    } catch (err) {
      next(err);
    }
  }

  async update(req, res, next) {
    try {
      const { maNguoiDung } = req.params;
      const existing = await taiKhoanRepo.findById(maNguoiDung);
      if (!existing) {
        return res.status(404).json({
          success: false,
          message: 'Không tìm thấy tài khoản.',
        });
      }

      const validation = TaiKhoanModel.validateUpdate(req.body);
      if (!validation.isValid) {
        return res.status(400).json({
          success: false,
          message: validation.errors.join(' '),
          errors: validation.errors,
        });
      }

      const updated = await taiKhoanRepo.updateAccount(
        maNguoiDung,
        validation.data
      );
      return res.status(200).json({
        success: true,
        message: 'Cập nhật tài khoản thành công.',
        data: updated,
      });
    } catch (err) {
      next(err);
    }
  }

  async toggleStatus(req, res, next) {
    try {
      const { maNguoiDung } = req.params;
      const existing = await taiKhoanRepo.findById(maNguoiDung);
      if (!existing) {
        return res.status(404).json({
          success: false,
          message: 'Không tìm thấy tài khoản.',
        });
      }

      const nextStatus =
        req.body.trangThaiHoatDong !== undefined
          ? Boolean(req.body.trangThaiHoatDong)
          : !Boolean(existing.TrangThaiHoatDong);

      await taiKhoanRepo.toggleStatus(maNguoiDung, nextStatus);
      const updated = await taiKhoanRepo.findById(maNguoiDung);

      return res.status(200).json({
        success: true,
        message: nextStatus
          ? 'Đã mở khóa tài khoản.'
          : 'Đã khóa tài khoản.',
        data: updated,
      });
    } catch (err) {
      next(err);
    }
  }

  async resetPassword(req, res, next) {
    try {
      const { maNguoiDung } = req.params;
      const matKhauMoi = (req.body.matKhauMoi || req.body.MatKhau || '').trim();

      if (!matKhauMoi || matKhauMoi.length < 6) {
        return res.status(400).json({
          success: false,
          message: 'Mật khẩu mới tối thiểu 6 ký tự.',
        });
      }

      const existing = await taiKhoanRepo.findById(maNguoiDung);
      if (!existing) {
        return res.status(404).json({
          success: false,
          message: 'Không tìm thấy tài khoản.',
        });
      }

      await taiKhoanRepo.resetPassword(maNguoiDung, matKhauMoi);
      return res.status(200).json({
        success: true,
        message: 'Đặt lại mật khẩu thành công.',
      });
    } catch (err) {
      next(err);
    }
  }
  async remove(req, res, next) {
    try {
      const { maNguoiDung } = req.params;
      const result = await taiKhoanRepo.deleteAccount(maNguoiDung);
      return res.status(result.status).json({
        success: result.ok,
        message: result.message,
      });
    } catch (err) {
      next(err);
    }
  }
}

module.exports = new TaiKhoanController();