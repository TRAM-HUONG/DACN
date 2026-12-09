const db = require('../config/db');

async function getConnectionPool() {
  if (db.poolPromise) {
    return await db.poolPromise;
  }
  if (typeof db.getPool === 'function') {
    return await db.getPool();
  }
  return await db;
}

const sqlType = db.sql || require('mssql');

class ThoiKhoaBieuRepository {
  async getBySinhVien(maSinhVien, maHocKy = null) {
    const pool = await getConnectionPool();
    const request = pool
      .request()
      .input('MaSinhVien', sqlType.VarChar(20), maSinhVien);

    let whereHocKy = '';
    if (maHocKy) {
      request.input('MaHocKy', sqlType.VarChar(20), maHocKy);
      whereHocKy = 'AND lhp.MaHocKy = @MaHocKy';
    }

    const result = await request.query(`
      SELECT
        kq.MaKetQua AS MaDangKy,
        sv.MaSinhVien,
        COALESCE(kq.LoaiHoc, N'HocTheoKeHoach') AS LoaiHoc,
        lhp.MaLopHocPhan,
        lhp.TenNhom,
        lhp.MaHocKy,
        hk.TenHocKy,
        hk.NamHoc,
        hk.TrangThaiHocKy,
        lhp.PhongHoc,
        lhp.LichHoc,
        lhp.MaGiangVien,
        gv.HoTen AS TenGiangVien,
        mh.MaMonHoc,
        mh.TenMonHoc,
        mh.SoTinChi,
        mh.SoTietLyThuyet,
        mh.SoTietThucHanh,
        COALESCE(kq.TrangThaiMon, N'DangHoc') AS TrangThaiMon,
        kq.DiemTongKet
      FROM dbo.SinhVien sv
      INNER JOIN dbo.LopHanhChinh lhc
        ON lhc.MaLopHanhChinh = sv.MaLopHanhChinh
      INNER JOIN dbo.LopHocPhan lhp
        ON lhp.MaLopHanhChinh = lhc.MaLopHanhChinh
        OR EXISTS (
          SELECT 1
          FROM dbo.KetQuaHocTap kqSub
          WHERE kqSub.MaSinhVien = sv.MaSinhVien
            AND kqSub.MaLopHocPhan = lhp.MaLopHocPhan
        )
      INNER JOIN dbo.MonHoc mh
        ON mh.MaMonHoc = lhp.MaMonHoc
      INNER JOIN dbo.HocKy hk
        ON hk.MaHocKy = lhp.MaHocKy
      LEFT JOIN dbo.NguoiDung gv
        ON gv.MaNguoiDung = lhp.MaGiangVien
      LEFT JOIN dbo.KetQuaHocTap kq
        ON kq.MaSinhVien = sv.MaSinhVien
       AND kq.MaLopHocPhan = lhp.MaLopHocPhan
      WHERE sv.MaSinhVien = @MaSinhVien
        ${whereHocKy}
      ORDER BY lhp.MaHocKy DESC, lhp.LichHoc ASC, mh.MaMonHoc ASC
    `);

    return result.recordset || [];
  }

  async getHocKyBySinhVien(maSinhVien) {
    const pool = await getConnectionPool();
    const result = await pool
      .request()
      .input('MaSinhVien', sqlType.VarChar(20), maSinhVien)
      .query(`
        SELECT DISTINCT
          hk.MaHocKy,
          hk.TenHocKy,
          hk.NamHoc,
          hk.TrangThaiHocKy
        FROM dbo.SinhVien sv
        INNER JOIN dbo.LopHanhChinh lhc
          ON lhc.MaLopHanhChinh = sv.MaLopHanhChinh
        INNER JOIN dbo.LopHocPhan lhp
          ON lhp.MaLopHanhChinh = lhc.MaLopHanhChinh
          OR EXISTS (
            SELECT 1
            FROM dbo.KetQuaHocTap kqSub
            WHERE kqSub.MaSinhVien = sv.MaSinhVien
              AND kqSub.MaLopHocPhan = lhp.MaLopHocPhan
          )
        INNER JOIN dbo.HocKy hk
          ON hk.MaHocKy = lhp.MaHocKy
        WHERE sv.MaSinhVien = @MaSinhVien
        ORDER BY hk.MaHocKy DESC
      `);

    return result.recordset || [];
  }
}

module.exports = new ThoiKhoaBieuRepository();