const jwt = require('jsonwebtoken');
const bcrypt = require('bcryptjs'); // Nếu chưa cài: npm install jsonwebtoken bcryptjs
const authRepository = require('../repositories/authrepository');
const AuthModel = require('../models/authmodel');

const JWT_SECRET = process.env.JWT_SECRET || 'dacn_he_thong_canh_bao_hoc_tap_secret';

class AuthController {
  async login(req, res) {
    try {
      const tenDangNhap = (req.body.TenDangNhap || req.body.tenDangNhap || '').trim();
      const matKhau = req.body.MatKhau || req.body.matKhau || '';

      if (!tenDangNhap || !matKhau) {
        return res.status(400).json({
          success: false,
          message: 'Vui lòng nhập đầy đủ tên đăng nhập và mật khẩu.',
        });
      }

      const userRow = await authRepository.findUserByUsername(tenDangNhap);
      if (!userRow) {
        return res.status(401).json({
          success: false,
          message: 'Tên đăng nhập hoặc mật khẩu không chính xác.',
        });
      }

      if (!userRow.TrangThaiHoatDong) {
        return res.status(403).json({
          success: false,
          message: 'Tài khoản đã bị khóa hoặc ngừng hoạt động.',
        });
      }

      // Kiểm tra mật khẩu:
      // 1. Nếu là hash bcrypt hợp lệ -> dùng bcrypt.compare
      // 2. Hỗ trợ thêm chuỗi hash mẫu trong SQL seed để tiện test đồ án
      let isPasswordValid = false;
      if (userRow.MatKhau === '$2b$10$MauHashMatKhau123456') {
        isPasswordValid = matKhau === '123456';
      } else if (userRow.MatKhau && userRow.MatKhau.startsWith('$2')) {
        isPasswordValid = await bcrypt.compare(matKhau, userRow.MatKhau);
      } else {
        isPasswordValid = matKhau === userRow.MatKhau;
      }

      if (!isPasswordValid) {
        return res.status(401).json({
          success: false,
          message: 'Tên đăng nhập hoặc mật khẩu không chính xác.',
        });
      }

      const publicUser = AuthModel.toPublicUser(userRow);

      const token = jwt.sign(
        {
          maNguoiDung: publicUser.maNguoiDung,
          tenDangNhap: publicUser.tenDangNhap,
          vaiTro: publicUser.vaiTro,
          maSinhVien: publicUser.maSinhVien,
        },
        JWT_SECRET,
        { expiresIn: '24h' }
      );

      return res.status(200).json({
        success: true,
        message: 'Đăng nhập thành công.',
        token,
        user: {
          ...publicUser,
          // Giữ cả tên cột gốc để frontend đọc kiểu nào cũng khớp
          MaNguoiDung: publicUser.maNguoiDung,
          TenDangNhap: publicUser.tenDangNhap,
          HoTen: publicUser.hoTen,
          VaiTro: publicUser.vaiTro,
          MaSinhVien: publicUser.maSinhVien,
          MaLopHanhChinh: publicUser.maLopHanhChinh,
        },
      });
    } catch (error) {
      console.error('Lỗi đăng nhập:', error);
      return res.status(500).json({
        success: false,
        message: 'Lỗi hệ thống khi xử lý đăng nhập.',
      });
    }
  }
}

module.exports = new AuthController();