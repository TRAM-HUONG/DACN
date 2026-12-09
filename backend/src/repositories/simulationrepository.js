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

class SimulationRepository {
  async getStudentAndSummary(maSinhVien) {
    const pool = await getConnectionPool();
    const svResult = await pool
      .request()
      .input('MaSinhVien', sqlType.VarChar(20), maSinhVien)
      .query(`
        SELECT TOP 1
          sv.MaSinhVien,
          nd.HoTen,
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

    const student = svResult.recordset[0] || null;
    if (!student) return null;

    const tkResult = await pool
      .request()
      .input('MaSinhVien', sqlType.VarChar(20), maSinhVien)
      .query(`
        SELECT
          tk.MaHocKy,
          hk.TenHocKy,
          hk.TrangThaiHocKy,
          tk.SoTinChiDangKy,
          tk.SoTinChiDat,
          tk.SoTinChiNo,
          tk.SoTinChiTichLuy,
          tk.DiemGPA,
          tk.DiemCPA,
          tk.XepLoaiHocLuc
        FROM dbo.TongKetHocKy tk
        LEFT JOIN dbo.HocKy hk ON hk.MaHocKy = tk.MaHocKy
        WHERE tk.MaSinhVien = @MaSinhVien
        ORDER BY tk.MaHocKy DESC
      `);

    const resultsQuery = await pool
      .request()
      .input('MaSinhVien', sqlType.VarChar(20), maSinhVien)
      .query(`
        SELECT
          lhp.MaHocKy,
          hk.TenHocKy,
          mh.MaMonHoc,
          mh.TenMonHoc,
          mh.SoTinChi,
          mh.MaMonTienQuyet,
          lhp.MaLopHocPhan,
          lhp.TenNhom,
          COALESCE(kq.LoaiHoc, N'HocTheoKeHoach') AS LoaiHoc,
          COALESCE(kq.TyLeGiuaKyApDung, ts.TyLeGiuaKy, mh.TyLeGiuaKy) AS TyLeGiuaKy,
          COALESCE(kq.TyLeCuoiKyApDung, ts.TyLeCuoiKy, mh.TyLeCuoiKy) AS TyLeCuoiKy,
          kq.DiemGiuaKy,
          kq.DiemCuoiKy,
          kq.DiemTongKet,
          kq.DiemChu,
          kq.DiemHe4,
          COALESCE(kq.TrangThaiMon, N'DangHoc') AS TrangThaiMon
        FROM dbo.KetQuaHocTap kq
        INNER JOIN dbo.LopHocPhan lhp ON lhp.MaLopHocPhan = kq.MaLopHocPhan
        INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
        LEFT JOIN dbo.HocKy hk ON hk.MaHocKy = lhp.MaHocKy
        LEFT JOIN dbo.CauHinhTrongSoMonHoc ts
          ON ts.MaMonHoc = mh.MaMonHoc AND ts.MaHocKy = lhp.MaHocKy
        WHERE kq.MaSinhVien = @MaSinhVien
        ORDER BY lhp.MaHocKy DESC, mh.MaMonHoc ASC
      `);

    return {
      student,
      semestersSummary: tkResult.recordset || [],
      courseResults: resultsQuery.recordset || [],
    };
  }

  async getCurriculumByMajor(maNganh, maSinhVien) {
    const pool = await getConnectionPool();
    const result = await pool
      .request()
      .input('MaNganh', sqlType.VarChar(20), maNganh)
      .input('MaSinhVien', sqlType.VarChar(20), maSinhVien)
      .query(`
        WITH LatestRecord AS (
          SELECT
            lhp.MaMonHoc,
            lhp.MaHocKy AS MaHocKyDaHoc,
            kq.TrangThaiMon,
            kq.DiemGiuaKy,
            kq.DiemCuoiKy,
            kq.DiemTongKet,
            kq.DiemChu,
            kq.DiemHe4,
            ROW_NUMBER() OVER (
              PARTITION BY lhp.MaMonHoc
              ORDER BY lhp.MaHocKy DESC, kq.MaKetQua DESC
            ) AS rn
          FROM dbo.KetQuaHocTap kq
          INNER JOIN dbo.LopHocPhan lhp ON lhp.MaLopHocPhan = kq.MaLopHocPhan
          WHERE kq.MaSinhVien = @MaSinhVien
        )
        SELECT
          ctk.HocKyDuKien,
          ctk.BatBuoc,
          mh.MaMonHoc,
          mh.TenMonHoc,
          mh.SoTinChi,
          mh.MaMonTienQuyet,
          mh.TyLeGiuaKy,
          mh.TyLeCuoiKy,
          lr.MaHocKyDaHoc,
          lr.TrangThaiMon,
          lr.DiemGiuaKy,
          lr.DiemCuoiKy,
          lr.DiemTongKet,
          lr.DiemChu,
          lr.DiemHe4
        FROM dbo.ChuongTrinhKhung ctk
        INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = ctk.MaMonHoc
        LEFT JOIN LatestRecord lr ON lr.MaMonHoc = mh.MaMonHoc AND lr.rn = 1
        WHERE ctk.MaNganh = @MaNganh
        ORDER BY ctk.HocKyDuKien ASC, ctk.BatBuoc DESC, mh.MaMonHoc ASC
      `);

    return result.recordset || [];
  }

  async getHistoryByStudent(maSinhVien) {
    const pool = await getConnectionPool();
    const result = await pool
      .request()
      .input('MaSinhVien', sqlType.VarChar(20), maSinhVien)
      .query(`
        SELECT TOP 30
          MaLichSuMoPhong,
          MaSinhVien,
          HocKyDuKien,
          TenKichBan,
          CpaHienTai,
          CpaDuKien,
          GpaMoPhong,
          CpaMucTieu,
          TinChiTichLuyDuKien,
          TinChiNoDuKien,
          SoMonMoPhong,
          ChiTietMonJson,
          NgayTao
        FROM dbo.LichSuMoPhong
        WHERE MaSinhVien = @MaSinhVien
        ORDER BY NgayTao DESC, MaLichSuMoPhong DESC
      `);

    return result.recordset || [];
  }

  async createHistory(payload) {
    const pool = await getConnectionPool();
    const detailsJson = JSON.stringify(payload.chiTietMon || []);
    const soMon = Array.isArray(payload.chiTietMon)
      ? payload.chiTietMon.length
      : 0;

    await pool
      .request()
      .input('MaSinhVien', sqlType.VarChar(20), payload.maSinhVien)
      .input('HocKyDuKien', sqlType.Int, payload.hocKyDuKien)
      .input('TenKichBan', sqlType.NVarChar(150), payload.tenKichBan)
      .input('CpaHienTai', sqlType.Decimal(4, 2), payload.cpaHienTai)
      .input('CpaDuKien', sqlType.Decimal(4, 2), payload.cpaDuKien)
      .input('GpaMoPhong', sqlType.Decimal(4, 2), payload.gpaMoPhong)
      .input('CpaMucTieu', sqlType.Decimal(4, 2), payload.cpaMucTieu)
      .input(
        'TinChiTichLuyDuKien',
        sqlType.Int,
        payload.tinChiTichLuyDuKien
      )
      .input('TinChiNoDuKien', sqlType.Int, payload.tinChiNoDuKien)
      .input('SoMonMoPhong', sqlType.Int, soMon)
      .input('ChiTietMonJson', sqlType.NVarChar(sqlType.MAX), detailsJson)
      .query(`
        INSERT INTO dbo.LichSuMoPhong (
          MaSinhVien,
          HocKyDuKien,
          TenKichBan,
          CpaHienTai,
          CpaDuKien,
          GpaMoPhong,
          CpaMucTieu,
          TinChiTichLuyDuKien,
          TinChiNoDuKien,
          SoMonMoPhong,
          ChiTietMonJson
        )
        VALUES (
          @MaSinhVien,
          @HocKyDuKien,
          @TenKichBan,
          @CpaHienTai,
          @CpaDuKien,
          @GpaMoPhong,
          @CpaMucTieu,
          @TinChiTichLuyDuKien,
          @TinChiNoDuKien,
          @SoMonMoPhong,
          @ChiTietMonJson
        )
      `);

    return await this.getHistoryByStudent(payload.maSinhVien);
  }

  async deleteHistoryById(id) {
    const pool = await getConnectionPool();
    const result = await pool
      .request()
      .input('MaLichSuMoPhong', sqlType.Int, id)
      .query(
        'DELETE FROM dbo.LichSuMoPhong WHERE MaLichSuMoPhong = @MaLichSuMoPhong'
      );
    return (result.rowsAffected?.[0] || 0) > 0;
  }
}

module.exports = new SimulationRepository();

