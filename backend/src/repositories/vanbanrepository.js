const sql = require('mssql');
const poolPromise = require('../config/db');
const VanBanModel = require('../models/vanbanmodel');

class VanBanRepository {
  async findAll({ q = '', loai = '' } = {}) {
    const pool = await poolPromise;
    const result = await pool.request()
      .input('q', sql.NVarChar, String(q).trim())
      .input('loai', sql.NVarChar, String(loai).trim())
      .query(`
        SELECT
          MaVanBan,
          SoKyHieu,
          TieuDe,
          LoaiVanBan,
          NgayBanHanh,
          NoiDungTomTat,
          TenFileDinhKem
        FROM VanBanChiDao
        WHERE (@loai = '' OR @loai = N'Tất cả' OR LoaiVanBan = @loai)
          AND (
            @q = '' OR
            TieuDe LIKE N'%' + @q + N'%' OR
            SoKyHieu LIKE N'%' + @q + N'%' OR
            NoiDungTomTat LIKE N'%' + @q + N'%'
          )
        ORDER BY NgayBanHanh DESC, MaVanBan DESC;
      `);

    return result.recordset.map((row) => VanBanModel.fromRow(row));
  }

  async findById(maVanBan) {
    const pool = await poolPromise;
    const result = await pool.request()
      .input('maVanBan', sql.Int, Number(maVanBan))
      .query(`
        SELECT
          MaVanBan,
          SoKyHieu,
          TieuDe,
          LoaiVanBan,
          NgayBanHanh,
          NoiDungTomTat,
          TenFileDinhKem
        FROM VanBanChiDao
        WHERE MaVanBan = @maVanBan;
      `);

    return VanBanModel.fromRow(result.recordset[0]);
  }
}

module.exports = new VanBanRepository();