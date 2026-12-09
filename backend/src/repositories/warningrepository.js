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

class WarningRepository {
  async getWarningsByStudent(maSinhVien, maHocKy = null) {
    const pool = await getConnectionPool();
    const request = pool
      .request()
      .input('MaSinhVien', sqlType.VarChar(20), maSinhVien);

    let whereHocKy = '';
    if (maHocKy) {
      request.input('MaHocKy', sqlType.VarChar(20), maHocKy);
      whereHocKy = 'AND cb.MaHocKy = @MaHocKy';
    }

    const result = await request.query(`
      SELECT
        cb.MaCanhBao,
        cb.MaSinhVien,
        cb.MaHocKy,
        hk.TenHocKy,
        cb.LoaiCanhBao,
        cb.PhanLoaiVanDe,
        cb.MucCanhBao,
        cb.TieuDe,
        cb.LyDo,
        cb.MaNguoiGui,
        ng.HoTen AS TenNguoiGui,
        ng.VaiTro AS VaiTroNguoiGui,
        cb.MaMonHoc,
        mh.TenMonHoc,
        mh.SoTinChi,
        mh.MaMonTienQuyet,
        mh.TyLeGiuaKy,
        mh.TyLeCuoiKy,
        cb.MaLopHocPhan,
        lhp.TenNhom,
        kq.TyLeGiuaKyApDung,
        kq.TyLeCuoiKyApDung,
        kq.DiemGiuaKy,
        kq.DiemCuoiKy,
        kq.DiemTongKet,
        kq.DiemChu,
        kq.DiemHe4,
        kq.TrangThaiMon,
        cb.DaDoc,
        cb.DaXuLy,
        cb.NgayTao,
        cb.NgayXuLy
      FROM dbo.CanhBaoHocTap cb
      LEFT JOIN dbo.HocKy hk
        ON hk.MaHocKy = cb.MaHocKy
      LEFT JOIN dbo.NguoiDung ng
        ON ng.MaNguoiDung = cb.MaNguoiGui
      LEFT JOIN dbo.MonHoc mh
        ON mh.MaMonHoc = cb.MaMonHoc
      LEFT JOIN dbo.LopHocPhan lhp
        ON lhp.MaLopHocPhan = cb.MaLopHocPhan
      LEFT JOIN dbo.KetQuaHocTap kq
        ON kq.MaSinhVien = cb.MaSinhVien
       AND (
         (cb.MaLopHocPhan IS NOT NULL AND kq.MaLopHocPhan = cb.MaLopHocPhan)
         OR (
           cb.MaLopHocPhan IS NULL
           AND cb.MaMonHoc IS NOT NULL
           AND lhp.MaMonHoc = cb.MaMonHoc
           AND (cb.MaHocKy IS NULL OR lhp.MaHocKy = cb.MaHocKy)
         )
       )
      WHERE cb.MaSinhVien = @MaSinhVien
        ${whereHocKy}
      ORDER BY cb.DaXuLy ASC, cb.DaDoc ASC, cb.NgayTao DESC, cb.MaCanhBao DESC
    `);

    return result.recordset || [];
  }

  async getCourseResultsByStudent(maSinhVien, maHocKy = null) {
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
        lhp.MaHocKy,
        hk.TenHocKy,
        mh.MaMonHoc,
        mh.TenMonHoc,
        mh.SoTinChi,
        mh.MaMonTienQuyet,
        mh.TyLeGiuaKy,
        mh.TyLeCuoiKy,
        lhp.MaLopHocPhan,
        lhp.TenNhom,
        kq.TyLeGiuaKyApDung,
        kq.TyLeCuoiKyApDung,
        kq.DiemGiuaKy,
        kq.DiemCuoiKy,
        kq.DiemTongKet,
        kq.DiemChu,
        kq.DiemHe4,
        kq.TrangThaiMon
      FROM dbo.KetQuaHocTap kq
      INNER JOIN dbo.LopHocPhan lhp
        ON lhp.MaLopHocPhan = kq.MaLopHocPhan
      INNER JOIN dbo.MonHoc mh
        ON mh.MaMonHoc = lhp.MaMonHoc
      LEFT JOIN dbo.HocKy hk
        ON hk.MaHocKy = lhp.MaHocKy
      WHERE kq.MaSinhVien = @MaSinhVien
        ${whereHocKy}
      ORDER BY lhp.MaHocKy DESC, mh.MaMonHoc ASC
    `);

    return result.recordset || [];
  }

  async getStudentSemesters(maSinhVien) {
    const pool = await getConnectionPool();
    const result = await pool
      .request()
      .input('MaSinhVien', sqlType.VarChar(20), maSinhVien)
      .query(`
        SELECT DISTINCT hk.MaHocKy, hk.TenHocKy, hk.NamHoc, hk.TrangThaiHocKy
        FROM dbo.HocKy hk
        WHERE EXISTS (
          SELECT 1
          FROM dbo.KetQuaHocTap kq
          INNER JOIN dbo.LopHocPhan lhp ON lhp.MaLopHocPhan = kq.MaLopHocPhan
          WHERE kq.MaSinhVien = @MaSinhVien AND lhp.MaHocKy = hk.MaHocKy
        )
        OR EXISTS (
          SELECT 1
          FROM dbo.LopHocPhan lhp
          INNER JOIN dbo.LopHanhChinh lhc ON lhc.MaLopHanhChinh = lhp.MaLopHanhChinh
          INNER JOIN dbo.SinhVien sv ON sv.MaLopHanhChinh = lhc.MaLopHanhChinh
          WHERE sv.MaSinhVien = @MaSinhVien AND lhp.MaHocKy = hk.MaHocKy
        )
        OR EXISTS (
          SELECT 1
          FROM dbo.CanhBaoHocTap cb
          WHERE cb.MaSinhVien = @MaSinhVien AND cb.MaHocKy = hk.MaHocKy
        )
        ORDER BY hk.MaHocKy DESC
      `);

    return result.recordset || [];
  }

  async updateWarningStatus(maCanhBao, maSinhVien, { daDoc, daXuLy }) {
    const pool = await getConnectionPool();
    const request = pool
      .request()
      .input('MaCanhBao', sqlType.Int, maCanhBao)
      .input('MaSinhVien', sqlType.VarChar(20), maSinhVien);

    const sets = [];
    if (typeof daDoc === 'boolean') {
      request.input('DaDoc', sqlType.Bit, daDoc ? 1 : 0);
      sets.push('DaDoc = @DaDoc');
    }
    if (typeof daXuLy === 'boolean') {
      request.input('DaXuLy', sqlType.Bit, daXuLy ? 1 : 0);
      sets.push('DaXuLy = @DaXuLy');
      sets.push(daXuLy ? 'NgayXuLy = SYSDATETIME()' : 'NgayXuLy = NULL');
    }

    if (sets.length === 0) return null;

    const result = await request.query(`
      UPDATE dbo.CanhBaoHocTap
      SET ${sets.join(', ')}
      WHERE MaCanhBao = @MaCanhBao
        AND MaSinhVien = @MaSinhVien;

      SELECT TOP 1 *
      FROM dbo.CanhBaoHocTap
      WHERE MaCanhBao = @MaCanhBao
        AND MaSinhVien = @MaSinhVien;
    `);

    return result.recordset[0] || null;
  }
}

module.exports = new WarningRepository();