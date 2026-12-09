const sql = require('mssql/msnodesqlv8');
const db = require('../config/db');

async function getPool() {
  const resolved = await db;
  if (resolved && typeof resolved.request === 'function') {
    return resolved;
  }
  if (resolved && resolved.poolPromise) {
    return resolved.poolPromise;
  }
  if (resolved && typeof resolved.getPool === 'function') {
    return resolved.getPool();
  }
  throw new Error('Không thể kết nối pool SQL Server từ config/db.js');
}

async function resolveMaSinhVien({ maSinhVien, userCode }) {
  const pool = await getPool();
  const request = pool.request();

  if (maSinhVien) {
    request.input('MaSinhVien', sql.VarChar(20), String(maSinhVien).trim());
    const res = await request.query(`
      SELECT TOP 1 MaSinhVien
      FROM dbo.SinhVien
      WHERE MaSinhVien = @MaSinhVien
    `);
    return res.recordset[0]?.MaSinhVien || null;
  }

  if (userCode) {
    request.input('UserCode', sql.VarChar(30), String(userCode).trim());
    const res = await request.query(`
      SELECT TOP 1 sv.MaSinhVien
      FROM dbo.SinhVien sv
      LEFT JOIN dbo.NguoiDung nd ON nd.MaNguoiDung = sv.MaNguoiDung
      WHERE sv.MaSinhVien = @UserCode
         OR sv.MaNguoiDung = @UserCode
         OR nd.TenDangNhap = @UserCode
    `);
    return res.recordset[0]?.MaSinhVien || null;
  }

  return null;
}

async function resolveMaGiangVien(rawKey) {
  if (!rawKey) return null;
  const pool = await getPool();
  const result = await pool
    .request()
    .input('Key', sql.VarChar(50), String(rawKey).trim())
    .query(`
      SELECT TOP 1 MaNguoiDung, HoTen, TenDangNhap, VaiTro
      FROM dbo.NguoiDung
      WHERE VaiTro IN ('GiangVien', 'CoVanHocTap')
        AND (MaNguoiDung = @Key OR TenDangNhap = @Key)
    `);
  return result.recordset[0] || null;
}

async function getLopHocPhanCuaSinhVien(maSinhVien) {
  const pool = await getPool();
  const result = await pool
    .request()
    .input('MaSinhVien', sql.VarChar(20), maSinhVien)
    .query(`
      SELECT DISTINCT
        lhp.MaLopHocPhan,
        lhp.MaMonHoc,
        mh.TenMonHoc,
        lhp.MaHocKy,
        lhp.TenNhom,
        lhp.LichHoc
      FROM dbo.SinhVien sv
      INNER JOIN dbo.LopHanhChinh lhc ON lhc.MaLopHanhChinh = sv.MaLopHanhChinh
      INNER JOIN dbo.LopHocPhan lhp
        ON lhp.MaLopHanhChinh = lhc.MaLopHanhChinh
        OR EXISTS (
          SELECT 1
          FROM dbo.KetQuaHocTap kq
          WHERE kq.MaSinhVien = sv.MaSinhVien
            AND kq.MaLopHocPhan = lhp.MaLopHocPhan
        )
      INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
      WHERE sv.MaSinhVien = @MaSinhVien
      ORDER BY lhp.MaHocKy DESC, lhp.MaLopHocPhan ASC
    `);
  return result.recordset;
}

async function getDonBySinhVien(maSinhVien) {
  const pool = await getPool();
  const result = await pool
    .request()
    .input('MaSinhVien', sql.VarChar(20), maSinhVien)
    .query(`
      SELECT
        d.MaDon,
        d.MaSinhVien,
        d.MaLopHocPhan,
        mh.TenMonHoc,
        d.TuNgay,
        d.DenNgay,
        d.LyDo,
        d.MinhChungUrl,
        d.TrangThaiDuyet,
        d.NguoiDuyet,
        d.GhiChuDuyet,
        d.NgayNop,
        d.NgayDuyet
      FROM dbo.DonXinNghiHoc d
      LEFT JOIN dbo.LopHocPhan lhp ON lhp.MaLopHocPhan = d.MaLopHocPhan
      LEFT JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
      WHERE d.MaSinhVien = @MaSinhVien
      ORDER BY d.NgayNop DESC, d.MaDon DESC
    `);
  return result.recordset;
}

async function getDonByIdAndSinhVien(maDon, maSinhVien) {
  const pool = await getPool();
  const result = await pool
    .request()
    .input('MaDon', sql.Int, maDon)
    .input('MaSinhVien', sql.VarChar(20), maSinhVien)
    .query(`
      SELECT TOP 1
        MaDon,
        MaSinhVien,
        MaLopHocPhan,
        MinhChungUrl,
        TrangThaiDuyet
      FROM dbo.DonXinNghiHoc
      WHERE MaDon = @MaDon AND MaSinhVien = @MaSinhVien
    `);
  return result.recordset[0] || null;
}

async function createDonXinNghiHoc({
  maSinhVien,
  maLopHocPhan,
  tuNgay,
  denNgay,
  lyDo,
  minhChungUrl,
}) {
  const pool = await getPool();
  const result = await pool
    .request()
    .input('MaSinhVien', sql.VarChar(20), maSinhVien)
    .input('MaLopHocPhan', sql.VarChar(30), maLopHocPhan || null)
    .input('TuNgay', sql.Date, tuNgay)
    .input('DenNgay', sql.Date, denNgay)
    .input('LyDo', sql.NVarChar(500), lyDo)
    .input('MinhChungUrl', sql.NVarChar(500), minhChungUrl || null)
    .query(`
      INSERT INTO dbo.DonXinNghiHoc (
        MaSinhVien,
        MaLopHocPhan,
        TuNgay,
        DenNgay,
        LyDo,
        MinhChungUrl,
        TrangThaiDuyet
      )
      OUTPUT
        INSERTED.MaDon,
        INSERTED.MaSinhVien,
        INSERTED.MaLopHocPhan,
        INSERTED.TuNgay,
        INSERTED.DenNgay,
        INSERTED.LyDo,
        INSERTED.MinhChungUrl,
        INSERTED.TrangThaiDuyet,
        INSERTED.NgayNop
      VALUES (
        @MaSinhVien,
        @MaLopHocPhan,
        @TuNgay,
        @DenNgay,
        @LyDo,
        @MinhChungUrl,
        'ChoDuyet'
      );
    `);

  return result.recordset[0];
}

async function deleteDonById(maDon, maSinhVien) {
  const pool = await getPool();
  const result = await pool
    .request()
    .input('MaDon', sql.Int, maDon)
    .input('MaSinhVien', sql.VarChar(20), maSinhVien)
    .query(`
      DELETE FROM dbo.DonXinNghiHoc
      OUTPUT DELETED.MaDon, DELETED.MinhChungUrl
      WHERE MaDon = @MaDon
        AND MaSinhVien = @MaSinhVien
        AND TrangThaiDuyet = 'ChoDuyet'
    `);
  return result.recordset[0] || null;
}

async function getDonChoGiangVien(maGiangVien, maLopHocPhan = null) {
  const pool = await getPool();
  const request = pool
    .request()
    .input('MaGiangVien', sql.VarChar(30), maGiangVien);

  let filterLhp = '';
  if (maLopHocPhan) {
    request.input('MaLopHocPhan', sql.VarChar(30), String(maLopHocPhan).trim());
    filterLhp = 'AND lhp.MaLopHocPhan = @MaLopHocPhan';
  }

  const result = await request.query(`
    SELECT DISTINCT
      d.MaDon,
      d.MaSinhVien,
      ndSv.HoTen AS HoTenSinhVien,
      sv.MaLopHanhChinh,
      lhc.TenLopHanhChinh,
      d.MaLopHocPhan,
      mh.MaMonHoc,
      mh.TenMonHoc,
      lhp.TenNhom,
      d.TuNgay,
      d.DenNgay,
      d.LyDo,
      d.MinhChungUrl,
      d.TrangThaiDuyet,
      d.NguoiDuyet,
      d.GhiChuDuyet,
      d.NgayNop,
      d.NgayDuyet
    FROM dbo.DonXinNghiHoc d
    INNER JOIN dbo.SinhVien sv ON sv.MaSinhVien = d.MaSinhVien
    INNER JOIN dbo.NguoiDung ndSv ON ndSv.MaNguoiDung = sv.MaNguoiDung
    LEFT JOIN dbo.LopHanhChinh lhc ON lhc.MaLopHanhChinh = sv.MaLopHanhChinh
    INNER JOIN dbo.LopHocPhan lhp
      ON lhp.MaGiangVien = @MaGiangVien
      AND (
        d.MaLopHocPhan = lhp.MaLopHocPhan
        OR (
          d.MaLopHocPhan IS NULL
          AND (
            lhp.MaLopHanhChinh = sv.MaLopHanhChinh
            OR EXISTS (
              SELECT 1
              FROM dbo.KetQuaHocTap kq
              WHERE kq.MaSinhVien = sv.MaSinhVien
                AND kq.MaLopHocPhan = lhp.MaLopHocPhan
            )
          )
        )
      )
    LEFT JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
    WHERE 1 = 1
      ${filterLhp}
    ORDER BY d.NgayNop DESC, d.MaDon DESC
  `);

  return result.recordset;
}

async function duyetDonNghiHoc({
  maDon,
  trangThaiDuyet,
  nguoiDuyet,
  ghiChuDuyet,
}) {
  const pool = await getPool();
  const result = await pool
    .request()
    .input('MaDon', sql.Int, maDon)
    .input('TrangThaiDuyet', sql.VarChar(20), trangThaiDuyet)
    .input('NguoiDuyet', sql.VarChar(50), nguoiDuyet || null)
    .input('GhiChuDuyet', sql.NVarChar(500), ghiChuDuyet || null)
    .query(`
      UPDATE dbo.DonXinNghiHoc
      SET
        TrangThaiDuyet = @TrangThaiDuyet,
        NguoiDuyet = @NguoiDuyet,
        GhiChuDuyet = @GhiChuDuyet,
        NgayDuyet = CASE WHEN @TrangThaiDuyet = 'ChoDuyet' THEN NULL ELSE GETDATE() END
      OUTPUT
        INSERTED.MaDon,
        INSERTED.MaSinhVien,
        INSERTED.MaLopHocPhan,
        INSERTED.TrangThaiDuyet,
        INSERTED.NguoiDuyet,
        INSERTED.GhiChuDuyet,
        INSERTED.NgayDuyet
      WHERE MaDon = @MaDon
    `);
  return result.recordset[0] || null;
}

module.exports = {
  resolveMaSinhVien,
  resolveMaGiangVien,
  getLopHocPhanCuaSinhVien,
  getDonBySinhVien,
  getDonByIdAndSinhVien,
  createDonXinNghiHoc,
  deleteDonById,
  getDonChoGiangVien,
  duyetDonNghiHoc,
};