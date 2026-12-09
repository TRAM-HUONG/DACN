const sql = require('mssql');
const poolPromise = require('../config/db');

class KhoaRepository {
  async findAll() {
    const pool = await poolPromise;
    const result = await pool.request().query(`
      SELECT
        MaKhoa,
        TenKhoa
      FROM Khoa
      ORDER BY TenKhoa, MaKhoa;
    `);

    return result.recordset.map((row) => ({
      maKhoa: row.MaKhoa,
      tenKhoa: row.TenKhoa,
    }));
  }
}

module.exports = new KhoaRepository();