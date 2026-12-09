const db = require('../config/db');

async function getConnectionPool() {
  if (db.poolPromise) return await db.poolPromise;
  if (typeof db.getPool === 'function') return await db.getPool();
  return db;
}

const sqlType = db.sql || require('mssql');

class PhuHuynhRepository {
  async resolveParentId(userOrCode) {
    const candidate =
      typeof userOrCode === 'string'
        ? userOrCode
        : userOrCode?.userCode ||
          userOrCode?.maNguoiDung ||
          userOrCode?.MaNguoiDung ||
          userOrCode?.username ||
          userOrCode?.tenDangNhap ||
          userOrCode?.TenDangNhap ||
          userOrCode?.id ||
          userOrCode?.sub;

    if (!candidate) return null;

    const pool = await getConnectionPool();
    const result = await pool
      .request()
      .input('Candidate', sqlType.VarChar(50), String(candidate).trim())
      .query(`
        SELECT TOP 1 MaNguoiDung
        FROM dbo.NguoiDung
        WHERE VaiTro = 'PhuHuynh'
          AND TrangThaiHoatDong = 1
          AND (MaNguoiDung = @Candidate OR TenDangNhap = @Candidate)
      `);

    return result.recordset?.[0]?.MaNguoiDung || null;
  }

  async getChildrenWithAdvisor(maPhuHuynh) {
    const pool = await getConnectionPool();
    const result = await pool
      .request()
      .input('MaPhuHuynh', sqlType.VarChar(30), maPhuHuynh)
      .query(`
        SELECT
          ph.MaPhuHuynh,
          ph.MoiQuanHe,
          ph.LaLienHeChinh,
          sv.MaSinhVien,
          nd_sv.HoTen AS HoTenSinhVien,
          nd_sv.Email AS EmailSinhVien,
          nd_sv.SoDienThoai AS SdtSinhVien,
          sv.NgayNhapHoc,
          sv.TrangThaiHocTap,
          lhc.MaLopHanhChinh,
          lhc.TenLopHanhChinh,
          lhc.KhoaHoc,
          ng.MaNganh,
          ng.TenNganh,
          k.MaKhoa,
          k.TenKhoa,
          cv.MaNguoiDung AS MaCoVanHocTap,
          cv.HoTen AS TenCoVanHocTap,
          cv.Email AS EmailCoVanHocTap,
          cv.SoDienThoai AS SdtCoVanHocTap
        FROM dbo.PhuHuynhSinhVien ph
        INNER JOIN dbo.SinhVien sv ON sv.MaSinhVien = ph.MaSinhVien
        INNER JOIN dbo.NguoiDung nd_sv ON nd_sv.MaNguoiDung = sv.MaNguoiDung
        INNER JOIN dbo.LopHanhChinh lhc ON lhc.MaLopHanhChinh = sv.MaLopHanhChinh
        LEFT JOIN dbo.NganhHoc ng ON ng.MaNganh = lhc.MaNganh
        LEFT JOIN dbo.Khoa k ON k.MaKhoa = ng.MaKhoa
        LEFT JOIN dbo.NguoiDung cv ON cv.MaNguoiDung = lhc.MaCoVanHocTap
        WHERE ph.MaPhuHuynh = @MaPhuHuynh
        ORDER BY ph.LaLienHeChinh DESC, sv.MaSinhVien ASC
      `);
    return result.recordset || [];
  }

  async getSemestersByStudent(maSinhVien) {
    const pool = await getConnectionPool();
    const result = await pool
      .request()
      .input('MaSinhVien', sqlType.VarChar(20), maSinhVien)
      .query(`
        SELECT
          tk.*,
          hk.TenHocKy,
          hk.NamHoc
        FROM dbo.TongKetHocKy tk
        LEFT JOIN dbo.HocKy hk ON hk.MaHocKy = tk.MaHocKy
        WHERE tk.MaSinhVien = @MaSinhVien
        ORDER BY tk.MaHocKy DESC
      `);
    return result.recordset || [];
  }

  async getGradesByStudent(maSinhVien) {
    const pool = await getConnectionPool();
    const result = await pool
      .request()
      .input('MaSinhVien', sqlType.VarChar(20), maSinhVien)
      .query(`
        SELECT
          kq.MaKetQua,
          kq.MaSinhVien,
          kq.MaLopHocPhan,
          lhp.MaHocKy,
          mh.MaMonHoc,
          mh.TenMonHoc,
          mh.SoTinChi,
          kq.TyLeGiuaKyApDung AS TyLeGiuaKy,
          kq.TyLeCuoiKyApDung AS TyLeCuoiKy,
          kq.DiemGiuaKy,
          kq.DiemCuoiKy,
          kq.DiemTongKet,
          kq.DiemChu,
          kq.DiemHe4,
          kq.TrangThaiMon
        FROM dbo.KetQuaHocTap kq
        INNER JOIN dbo.LopHocPhan lhp ON lhp.MaLopHocPhan = kq.MaLopHocPhan
        INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
        WHERE kq.MaSinhVien = @MaSinhVien
        ORDER BY lhp.MaHocKy DESC, mh.MaMonHoc ASC
      `);
    return result.recordset || [];
  }

  async getScheduleByStudent(maSinhVien) {
    const pool = await getConnectionPool();
    const result = await pool
      .request()
      .input('MaSinhVien', sqlType.VarChar(20), maSinhVien)
      .query(`
        SELECT
          lhp.MaLopHocPhan,
          lhp.MaHocKy,
          hk.TenHocKy,
          mh.MaMonHoc,
          mh.TenMonHoc,
          mh.SoTinChi,
          lhp.TenNhom,
          lhp.PhongHoc,
          lhp.ThuTrongTuan,
          lhp.TietBatDau,
          lhp.SoTiet,
          lhp.LichHoc,
          gv.MaNguoiDung AS MaGiangVien,
          gv.HoTen AS TenGiangVien,
          gv.Email AS EmailGiangVien,
          gv.SoDienThoai AS SdtGiangVien
        FROM dbo.KetQuaHocTap kq
        INNER JOIN dbo.LopHocPhan lhp ON lhp.MaLopHocPhan = kq.MaLopHocPhan
        INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
        LEFT JOIN dbo.HocKy hk ON hk.MaHocKy = lhp.MaHocKy
        LEFT JOIN dbo.NguoiDung gv ON gv.MaNguoiDung = lhp.MaGiangVien
        WHERE kq.MaSinhVien = @MaSinhVien
        ORDER BY lhp.MaHocKy DESC, lhp.ThuTrongTuan ASC, lhp.TietBatDau ASC
      `);
    return result.recordset || [];
  }

  async getAttendanceSummaryByStudent(maSinhVien) {
    const pool = await getConnectionPool();
    const result = await pool
      .request()
      .input('MaSinhVien', sqlType.VarChar(20), maSinhVien)
      .query(`
        WITH ThongKeBuoiHoc AS (
          SELECT MaLopHocPhan, COUNT(DISTINCT MaBuoiHoc) AS TongSoBuoi
          FROM dbo.BuoiHoc
          GROUP BY MaLopHocPhan
        )
        SELECT
          kq.MaSinhVien,
          lhp.MaLopHocPhan,
          lhp.MaHocKy,
          hk.TenHocKy,
          mh.MaMonHoc,
          mh.TenMonHoc,
          mh.SoTinChi,
          lhp.TenNhom,
          ISNULL(tbh.TongSoBuoi, 0) AS TongSoBuoi,
          SUM(CASE WHEN dd.TrangThai = 'CoMat' THEN 1 ELSE 0 END) AS SoBuoiCoMat,
          SUM(CASE WHEN dd.TrangThai = 'DiTre' THEN 1 ELSE 0 END) AS SoBuoiDiTre,
          SUM(CASE WHEN dd.TrangThai = 'VangCoPhep' THEN 1 ELSE 0 END) AS SoBuoiVangCoPhep,
          SUM(CASE WHEN dd.TrangThai = 'VangKhongPhep' THEN 1 ELSE 0 END) AS SoBuoiVangKhongPhep,
          SUM(CASE WHEN dd.TrangThai IN ('VangKhongPhep', 'VangCoPhep') THEN 1 ELSE 0 END) AS TongBuoiNghi,
          CASE
            WHEN SUM(CASE WHEN dd.TrangThai = 'VangKhongPhep' THEN 1 ELSE 0 END) >= 2
                 OR SUM(CASE WHEN dd.TrangThai IN ('VangKhongPhep', 'VangCoPhep') THEN 1 ELSE 0 END) >= 3
                 OR (ISNULL(tbh.TongSoBuoi, 0) > 0 AND (SUM(CASE WHEN dd.TrangThai IN ('VangKhongPhep', 'VangCoPhep') THEN 1 ELSE 0 END) * 100.0 / tbh.TongSoBuoi) >= 30.0)
              THEN N'CamThi'
            WHEN SUM(CASE WHEN dd.TrangThai IN ('VangKhongPhep', 'VangCoPhep') THEN 1 ELSE 0 END) >= 1
                 OR SUM(CASE WHEN dd.TrangThai = 'DiTre' THEN 1 ELSE 0 END) >= 2
              THEN N'CanhBaoNghiNhieu'
            ELSE N'BinhThuong'
          END AS TrangThaiChuyenCan
        FROM dbo.KetQuaHocTap kq
        INNER JOIN dbo.LopHocPhan lhp ON lhp.MaLopHocPhan = kq.MaLopHocPhan
        INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
        LEFT JOIN dbo.HocKy hk ON hk.MaHocKy = lhp.MaHocKy
        LEFT JOIN ThongKeBuoiHoc tbh ON tbh.MaLopHocPhan = lhp.MaLopHocPhan
        LEFT JOIN dbo.BuoiHoc bh ON bh.MaLopHocPhan = lhp.MaLopHocPhan
        LEFT JOIN dbo.ChiTietDiemDanh dd
          ON dd.MaBuoiHoc = bh.MaBuoiHoc AND dd.MaSinhVien = kq.MaSinhVien
        WHERE kq.MaSinhVien = @MaSinhVien
        GROUP BY
          kq.MaSinhVien, lhp.MaLopHocPhan, lhp.MaHocKy, hk.TenHocKy,
          mh.MaMonHoc, mh.TenMonHoc, mh.SoTinChi, lhp.TenNhom, tbh.TongSoBuoi
        ORDER BY lhp.MaHocKy DESC, mh.MaMonHoc ASC
      `);
    return result.recordset || [];
  }

  async getWarningsForParent(maPhuHuynh, maSinhVien) {
    const pool = await getConnectionPool();
    const result = await pool
      .request()
      .input('MaPhuHuynh', sqlType.VarChar(30), maPhuHuynh)
      .input('MaSinhVien', sqlType.VarChar(20), maSinhVien)
      .query(`
        SELECT
          cb.MaCanhBao,
          cb.MaHocKy,
          cb.LoaiCanhBao,
          cb.PhanLoaiVanDe,
          cb.MucCanhBao,
          cb.TieuDe,
          cb.LyDo,
          cb.MaMonHoc,
          mh.TenMonHoc,
          cb.NgayTao,
          cb.DaXuLy,
          ISNULL(cbph.DaDoc, 0) AS DaDoc,
          cbph.NgayDoc,
          cbph.PhanHoiPhuHuynh,
          cbph.NgayPhanHoi,
          ng_gui.HoTen AS NguoiGui
        FROM dbo.CanhBaoHocTap cb
        LEFT JOIN dbo.CanhBaoPhuHuynh cbph
          ON cbph.MaCanhBao = cb.MaCanhBao
         AND cbph.MaPhuHuynh = @MaPhuHuynh
         AND cbph.MaSinhVien = cb.MaSinhVien
        LEFT JOIN dbo.MonHoc mh ON mh.MaMonHoc = cb.MaMonHoc
        LEFT JOIN dbo.NguoiDung ng_gui ON ng_gui.MaNguoiDung = cb.MaNguoiGui
        WHERE cb.MaSinhVien = @MaSinhVien
          AND (cb.GuiPhuHuynh = 1 OR cbph.MaPhuHuynh IS NOT NULL)
        ORDER BY cb.NgayTao DESC
      `);
    return result.recordset || [];
  }

  async getSchoolNoticesForParent(maPhuHuynh, maLopHanhChinh, maSinhVien = null) {
    const pool = await getConnectionPool();
    const result = await pool
      .request()
      .input('MaPhuHuynh', sqlType.VarChar(30), maPhuHuynh)
      .input('MaLopHanhChinh', sqlType.VarChar(30), maLopHanhChinh || null)
      .input('MaSinhVien', sqlType.VarChar(20), maSinhVien || null)
      .query(`
        SELECT
          tb.MaThongBao,
          tb.TieuDe,
          tb.NoiDung,
          tb.LoaiThongBao,
          tb.DoiTuongNhan,
          tb.MaLopHanhChinh,
          tb.NgayDang,
          nd.HoTen AS NguoiDang,
          ISNULL(phtb.DaDoc, 0) AS DaDoc,
          phtb.NgayDoc,
          phtb.NoiDungPhanHoi,
          phtb.NgayPhanHoi
        FROM dbo.ThongBaoChinhThuc tb
        LEFT JOIN dbo.NguoiDung nd ON nd.MaNguoiDung = tb.MaNguoiDang
        LEFT JOIN dbo.PhanHoiThongBao phtb
          ON phtb.MaThongBao = tb.MaThongBao
         AND phtb.MaNguoiNhan = @MaPhuHuynh
        WHERE tb.DoiTuongNhan IN ('TatCa', 'PhuHuynh')
          AND (
            tb.MaLopHanhChinh IS NULL
            OR @MaLopHanhChinh IS NULL
            OR LTRIM(RTRIM(tb.MaLopHanhChinh)) = ''
            OR tb.MaLopHanhChinh = @MaLopHanhChinh
          )
        ORDER BY tb.NgayDang DESC, tb.MaThongBao DESC
      `);
    return result.recordset || [];
  }

  async replyWarning({ maCanhBao, maPhuHuynh, maSinhVien, phanHoi }) {
    const pool = await getConnectionPool();
    await pool
      .request()
      .input('MaCanhBao', sqlType.Int, maCanhBao)
      .input('MaPhuHuynh', sqlType.VarChar(30), maPhuHuynh)
      .input('MaSinhVien', sqlType.VarChar(20), maSinhVien)
      .input('PhanHoi', sqlType.NVarChar(500), phanHoi || null)
      .query(`
        MERGE dbo.CanhBaoPhuHuynh AS target
        USING (SELECT @MaCanhBao AS MaCanhBao, @MaPhuHuynh AS MaPhuHuynh) AS src
        ON (target.MaCanhBao = src.MaCanhBao AND target.MaPhuHuynh = src.MaPhuHuynh)
        WHEN MATCHED THEN
          UPDATE SET
            DaDoc = 1,
            NgayDoc = ISNULL(target.NgayDoc, SYSDATETIME()),
            PhanHoiPhuHuynh = CASE WHEN @PhanHoi IS NOT NULL AND LEN(@PhanHoi) > 0 THEN @PhanHoi ELSE target.PhanHoiPhuHuynh END,
            NgayPhanHoi = CASE WHEN @PhanHoi IS NOT NULL AND LEN(@PhanHoi) > 0 THEN SYSDATETIME() ELSE target.NgayPhanHoi END
        WHEN NOT MATCHED THEN
          INSERT (MaCanhBao, MaPhuHuynh, MaSinhVien, DaDoc, NgayDoc, PhanHoiPhuHuynh, NgayPhanHoi)
          VALUES (
            @MaCanhBao, @MaPhuHuynh, @MaSinhVien, 1, SYSDATETIME(),
            @PhanHoi, CASE WHEN @PhanHoi IS NOT NULL AND LEN(@PhanHoi) > 0 THEN SYSDATETIME() ELSE NULL END
          );
      `);
  }

  async replyNotice({ maThongBao, maPhuHuynh, maSinhVien, noiDungPhanHoi }) {
    const pool = await getConnectionPool();
    await pool
      .request()
      .input('MaThongBao', sqlType.Int, maThongBao)
      .input('MaPhuHuynh', sqlType.VarChar(30), maPhuHuynh)
      .input('MaSinhVien', sqlType.VarChar(20), maSinhVien || null)
      .input('NoiDungPhanHoi', sqlType.NVarChar(sqlType.MAX), noiDungPhanHoi || null)
      .query(`
        MERGE dbo.PhanHoiThongBao AS target
        USING (SELECT @MaThongBao AS MaThongBao, @MaPhuHuynh AS MaNguoiNhan) AS src
        ON (target.MaThongBao = src.MaThongBao AND target.MaNguoiNhan = src.MaNguoiNhan)
        WHEN MATCHED THEN
          UPDATE SET
            DaDoc = 1,
            NgayDoc = ISNULL(target.NgayDoc, SYSDATETIME()),
            NoiDungPhanHoi = CASE WHEN @NoiDungPhanHoi IS NOT NULL AND LEN(@NoiDungPhanHoi) > 0 THEN @NoiDungPhanHoi ELSE target.NoiDungPhanHoi END,
            NgayPhanHoi = CASE WHEN @NoiDungPhanHoi IS NOT NULL AND LEN(@NoiDungPhanHoi) > 0 THEN SYSDATETIME() ELSE target.NgayPhanHoi END
        WHEN NOT MATCHED THEN
          INSERT (MaThongBao, MaNguoiNhan, VaiTroNguoiGui, MaSinhVien, DaDoc, NgayDoc, NoiDungPhanHoi, NgayPhanHoi)
          VALUES (
            @MaThongBao, @MaPhuHuynh, 'PhuHuynh', @MaSinhVien, 1, SYSDATETIME(),
            @NoiDungPhanHoi, CASE WHEN @NoiDungPhanHoi IS NOT NULL AND LEN(@NoiDungPhanHoi) > 0 THEN SYSDATETIME() ELSE NULL END
          );
      `);
  }
}

module.exports = new PhuHuynhRepository();