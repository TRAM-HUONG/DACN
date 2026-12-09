const db = require('../config/db');

// Hỗ trợ cả 2 kiểu export phổ biến của config/db.js:
// - { sql, poolPromise }
// - { sql, getPool } hoặc pool trực tiếp
async function getConnectionPool() {
  if (db.poolPromise) {
    return await db.poolPromise;
  }
  if (typeof db.getPool === 'function') {
    return await db.getPool();
  }
  return db;
}

const sqlType = db.sql || require('mssql');

class AuthRepository {
  async findUserByUsername(tenDangNhap) {
    const pool = await getConnectionPool();
    const result = await pool
      .request()
      .input('TenDangNhap', sqlType.VarChar(50), tenDangNhap)
      .query(`
        SELECT TOP 1
          nd.MaNguoiDung,
          nd.TenDangNhap,
          nd.MatKhau,
          nd.HoTen,
          nd.Email,
          nd.SoDienThoai,
          nd.VaiTro,
          nd.TrangThaiHoatDong,
          sv.MaSinhVien,
          sv.MaLopHanhChinh,
          sv.TrangThaiHocTap
        FROM dbo.NguoiDung nd
        LEFT JOIN dbo.SinhVien sv ON sv.MaNguoiDung = nd.MaNguoiDung
        WHERE nd.TenDangNhap = @TenDangNhap
      `);

    return result.recordset[0] || null;
  }
}

module.exports = new AuthRepository();