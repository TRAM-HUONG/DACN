const sql = require('mssql');
const poolPromise = require('../config/db');
const { NganhHocModel } = require('../models/nganhhocmodel');

class NganhHocRepository {
  async findAll({ q = '', maKhoa = '' } = {}) {
    const pool = await poolPromise;
    const result = await pool.request()
      .input('q', sql.NVarChar, String(q).trim())
      .input('maKhoa', sql.VarChar, String(maKhoa).trim())
      .query(`
        SELECT
          nh.MaNganh,
          nh.TenNganh,
          nh.MaKhoa,
          k.TenKhoa,
          nh.TongTinChiYeuCau
        FROM dbo.NganhHoc nh
        JOIN dbo.Khoa k ON nh.MaKhoa = k.MaKhoa
        WHERE (@maKhoa = '' OR nh.MaKhoa = @maKhoa)
          AND (
            @q = '' OR
            nh.MaNganh LIKE N'%' + @q + N'%' OR
            nh.TenNganh LIKE N'%' + @q + N'%' OR
            k.TenKhoa LIKE N'%' + @q + N'%'
          )
        ORDER BY nh.MaNganh;
      `);

    return result.recordset.map((row) => NganhHocModel.fromRow(row));
  }

  async findById(maNganh) {
    const pool = await poolPromise;

    const nganhRes = await pool.request()
      .input('maNganh', sql.VarChar, maNganh)
      .query(`
        SELECT
          nh.MaNganh,
          nh.TenNganh,
          nh.MaKhoa,
          k.TenKhoa,
          nh.TongTinChiYeuCau
        FROM dbo.NganhHoc nh
        JOIN dbo.Khoa k ON nh.MaKhoa = k.MaKhoa
        WHERE nh.MaNganh = @maNganh;
      `);

    if (nganhRes.recordset.length === 0) {
      return null;
    }

    const monHocRes = await pool.request()
      .input('maNganh', sql.VarChar, maNganh)
      .query(`
        SELECT
          ctk.HocKyDuKien,
          ctk.BatBuoc,
          mh.MaMonHoc,
          mh.TenMonHoc,
          mh.SoTinChi,
          mh.SoTietLyThuyet,
          mh.SoTietThucHanh,
          mh.MaMonTienQuyet
        FROM dbo.ChuongTrinhKhung ctk
        JOIN dbo.MonHoc mh ON ctk.MaMonHoc = mh.MaMonHoc
        WHERE ctk.MaNganh = @maNganh
        ORDER BY ctk.HocKyDuKien, mh.MaMonHoc;
      `);

    const lopRes = await pool.request()
      .input('maNganh', sql.VarChar, maNganh)
      .query(`
        SELECT
          MaLopHanhChinh,
          TenLopHanhChinh,
          KhoaHoc,
          MaCoVanHocTap
        FROM dbo.LopHanhChinh
        WHERE MaNganh = @maNganh
        ORDER BY KhoaHoc DESC, MaLopHanhChinh;
      `);

    return NganhHocModel.fromDetail({
      nganh: nganhRes.recordset[0],
      chuongTrinhKhung: monHocRes.recordset,
      lopHanhChinh: lopRes.recordset,
    });
  }
}

module.exports = new NganhHocRepository();