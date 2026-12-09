const db = require('../config/db');

async function getPool() {
  if (db.poolPromise) return await db.poolPromise;
  if (typeof db.getPool === 'function') return await db.getPool();
  return db;
}

const sql = db.sql || require('mssql');

class SinhVienRepository {
  async getThongTinSinhVien(maSinhVien) {
    const pool = await getPool();
    const result = await pool
      .request()
      .input('MaSinhVien', sql.VarChar(20), maSinhVien)
      .query(`
        SELECT TOP 1
          sv.MaSinhVien,
          nd.HoTen,
          nd.Email,
          nd.SoDienThoai,
          sv.MaLopHanhChinh,
          lhc.TenLopHanhChinh,
          lhc.KhoaHoc,
          nh.MaNganh,
          nh.TenNganh,
          nh.TongTinChiYeuCau,
          sv.TrangThaiHocTap
        FROM dbo.SinhVien sv
        INNER JOIN dbo.NguoiDung nd ON nd.MaNguoiDung = sv.MaNguoiDung
        INNER JOIN dbo.LopHanhChinh lhc ON lhc.MaLopHanhChinh = sv.MaLopHanhChinh
        INNER JOIN dbo.NganhHoc nh ON nh.MaNganh = lhc.MaNganh
        WHERE sv.MaSinhVien = @MaSinhVien
      `);
    return result.recordset[0] || null;
  }

  async getTongKetCacKy(maSinhVien) {
    const pool = await getPool();
    const result = await pool
      .request()
      .input('MaSinhVien', sql.VarChar(20), maSinhVien)
      .query(`
        SELECT
          tk.MaSinhVien,
          tk.MaHocKy,
          hk.TenHocKy,
          hk.NamHoc,
          hk.TrangThaiHocKy,
          tk.SoTinChiDangKy,
          tk.SoTinChiDat,
          tk.SoTinChiNo,
          tk.SoTinChiTichLuy,
          tk.DiemGPA,
          tk.DiemCPA,
          tk.XepLoaiHocLuc
        FROM dbo.TongKetHocKy tk
        INNER JOIN dbo.HocKy hk ON hk.MaHocKy = tk.MaHocKy
        WHERE tk.MaSinhVien = @MaSinhVien
        ORDER BY tk.MaHocKy DESC
      `);
    return result.recordset;
  }

  async getBangDiemChiTiet(maSinhVien) {
    const pool = await getPool();
    const result = await pool
      .request()
      .input('MaSinhVien', sql.VarChar(20), maSinhVien)
      .query(`
        SELECT
          lhp.MaHocKy,
          hk.TenHocKy,
          mh.MaMonHoc,
          mh.TenMonHoc,
          mh.SoTinChi,
          lhp.MaLopHocPhan,
          lhp.TenNhom,
          COALESCE(kq.LoaiHoc, N'HocTheoKeHoach') AS LoaiHoc,
          COALESCE(kq.TyLeGiuaKyApDung, ch.TyLeGiuaKy, mh.TyLeGiuaKy) AS TyLeGiuaKy,
          COALESCE(kq.TyLeCuoiKyApDung, ch.TyLeCuoiKy, mh.TyLeCuoiKy) AS TyLeCuoiKy,
          kq.DiemGiuaKy,
          kq.DiemCuoiKy,
          kq.DiemTongKet,
          kq.DiemChu,
          kq.DiemHe4,
          COALESCE(kq.TrangThaiMon, N'DangHoc') AS TrangThaiMon
        FROM dbo.KetQuaHocTap kq
        INNER JOIN dbo.LopHocPhan lhp ON lhp.MaLopHocPhan = kq.MaLopHocPhan
        INNER JOIN dbo.HocKy hk ON hk.MaHocKy = lhp.MaHocKy
        INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
        LEFT JOIN dbo.CauHinhTrongSoMonHoc ch
               ON ch.MaMonHoc = lhp.MaMonHoc AND ch.MaHocKy = lhp.MaHocKy
        WHERE kq.MaSinhVien = @MaSinhVien
        ORDER BY lhp.MaHocKy DESC, mh.MaMonHoc ASC
      `);
    return result.recordset;
  }

  async getCanhBaoHocTap(maSinhVien) {
    const pool = await getPool();
    const result = await pool
      .request()
      .input('MaSinhVien', sql.VarChar(20), maSinhVien)
      .query(`
        SELECT
          cb.MaCanhBao,
          cb.MaHocKy,
          hk.TenHocKy,
          cb.MucCanhBao,
          cb.LyDo,
          cb.DaXuLy,
          cb.NgayTao
        FROM dbo.CanhBaoHocTap cb
        INNER JOIN dbo.HocKy hk ON hk.MaHocKy = cb.MaHocKy
        WHERE cb.MaSinhVien = @MaSinhVien
        ORDER BY cb.MaHocKy DESC, cb.NgayTao DESC
      `);
    return result.recordset;
  }
}

module.exports = new SinhVienRepository();