const VALID_ROLES = [
  'PhongDaoTao',
  'GiangVien',
  'CoVanHocTap',
  'SinhVien',
  'PhuHuynh',
];

class TaiKhoanModel {
  static validateCreate(body = {}) {
    const errors = [];
    const maNguoiDung = (body.maNguoiDung || body.MaNguoiDung || '').trim();
    const tenDangNhap = (body.tenDangNhap || body.TenDangNhap || '').trim();
    const matKhau = body.matKhau || body.MatKhau || '';
    const hoTen = (body.hoTen || body.HoTen || '').trim();
    const vaiTro = (body.vaiTro || body.VaiTro || '').trim();
    const maLopHanhChinh = (
      body.maLopHanhChinh ||
      body.MaLopHanhChinh ||
      ''
    ).trim();

    if (!maNguoiDung) errors.push('Mã người dùng là bắt buộc.');
    if (!tenDangNhap) errors.push('Tên đăng nhập là bắt buộc.');
    if (!matKhau || matKhau.length < 6) {
      errors.push('Mật khẩu tối thiểu 6 ký tự.');
    }
    if (!hoTen) errors.push('Họ tên là bắt buộc.');
    if (!VALID_ROLES.includes(vaiTro)) {
      errors.push('Vai trò không hợp lệ.');
    }
    if (vaiTro === 'SinhVien' && !maLopHanhChinh) {
      errors.push('Tài khoản Sinh viên cần chọn lớp hành chính.');
    }

    return {
      isValid: errors.length === 0,
      errors,
      data: {
        maNguoiDung,
        tenDangNhap,
        matKhau,
        hoTen,
        email: (body.email || body.Email || '').trim(),
        soDienThoai: (body.soDienThoai || body.SoDienThoai || '').trim(),
        vaiTro,
        trangThaiHoatDong:
          body.trangThaiHoatDong !== undefined
            ? Boolean(body.trangThaiHoatDong)
            : body.TrangThaiHoatDong !== undefined
              ? Boolean(body.TrangThaiHoatDong)
              : true,
        maSinhVien: (body.maSinhVien || body.MaSinhVien || tenDangNhap).trim(),
        maLopHanhChinh,
        trangThaiHocTap: (
          body.trangThaiHocTap ||
          body.TrangThaiHocTap ||
          'DangHoc'
        ).trim(),
        maSinhVienLienKet: (
          body.maSinhVienLienKet ||
          body.MaSinhVienLienKet ||
          ''
        ).trim(),
        moiQuanHe: (body.moiQuanHe || body.MoiQuanHe || 'PhuHuynh').trim(),
      },
    };
  }

  static validateUpdate(body = {}) {
    const errors = [];
    const hoTen = (body.hoTen || body.HoTen || '').trim();
    const vaiTro = (body.vaiTro || body.VaiTro || '').trim();

    if (!hoTen) errors.push('Họ tên là bắt buộc.');
    if (!VALID_ROLES.includes(vaiTro)) {
      errors.push('Vai trò không hợp lệ.');
    }

    return {
      isValid: errors.length === 0,
      errors,
      data: {
        hoTen,
        email: (body.email || body.Email || '').trim(),
        soDienThoai: (body.soDienThoai || body.SoDienThoai || '').trim(),
        vaiTro,
        trangThaiHoatDong:
          body.trangThaiHoatDong !== undefined
            ? Boolean(body.trangThaiHoatDong)
            : body.TrangThaiHoatDong !== undefined
              ? Boolean(body.TrangThaiHoatDong)
              : true,
        maLopHanhChinh: (
          body.maLopHanhChinh ||
          body.MaLopHanhChinh ||
          ''
        ).trim(),
      },
    };
  }
}

module.exports = TaiKhoanModel;