class AuthModel {
  static toPublicUser(row) {
    if (!row) return null;
    return {
      maNguoiDung: row.MaNguoiDung,
      tenDangNhap: row.TenDangNhap,
      hoTen: row.HoTen,
      email: row.Email,
      soDienThoai: row.SoDienThoai,
      vaiTro: row.VaiTro,
      trangThaiHoatDong: row.TrangThaiHoatDong,
      maSinhVien: row.MaSinhVien || null,
      maLopHanhChinh: row.MaLopHanhChinh || null,
      trangThaiHocTap: row.TrangThaiHocTap || null,
    };
  }
}

module.exports = AuthModel;