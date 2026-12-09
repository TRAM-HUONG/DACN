const db = require('../config/db');

async function getPool() {
  if (db.poolPromise) return await db.poolPromise;
  if (typeof db.getPool === 'function') return await db.getPool();
  return db;
}

const sql = db.sql || require('mssql');

class ThongBaoRepository {
  async getDanhSachLopHanhChinh() {
    const pool = await getPool();
    const result = await pool.request().query(`
      SELECT
        lhc.MaLopHanhChinh,
        lhc.TenLopHanhChinh,
        lhc.KhoaHoc,
        ng.TenNganh
      FROM dbo.LopHanhChinh lhc
      INNER JOIN dbo.NganhHoc ng ON ng.MaNganh = lhc.MaNganh
      ORDER BY lhc.MaLopHanhChinh ASC
    `);
    return result.recordset || [];
  }

  async getDanhSachHocKy() {
    const pool = await getPool();
    const result = await pool.request().query(`
      SELECT MaHocKy, TenHocKy, NamHoc, TrangThaiHocKy
      FROM dbo.HocKy
      ORDER BY MaHocKy DESC
    `);
    return result.recordset || [];
  }

  async getChiThoiKhoaBieu({ maHocKy, maLopHanhChinh } = {}) {
    const pool = await getPool();
    const result = await pool
      .request()
      .input('MaHocKy', sql.VarChar(20), maHocKy || null)
      .input('MaLopHanhChinh', sql.VarChar(30), maLopHanhChinh || null)
      .query(`
        SELECT
          lhp.MaLopHocPhan,
          lhp.MaHocKy,
          hk.TenHocKy,
          lhp.MaLopHanhChinh,
          lhc.TenLopHanhChinh,
          mh.MaMonHoc,
          mh.TenMonHoc,
          mh.SoTinChi,
          lhp.TenNhom,
          lhp.PhongHoc,
          lhp.ThuTrongTuan,
          lhp.TietBatDau,
          lhp.SoTiet,
          lhp.LichHoc
        FROM dbo.LopHocPhan lhp
        INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
        LEFT JOIN dbo.HocKy hk ON hk.MaHocKy = lhp.MaHocKy
        LEFT JOIN dbo.LopHanhChinh lhc ON lhc.MaLopHanhChinh = lhp.MaLopHanhChinh
        WHERE (@MaHocKy IS NULL OR lhp.MaHocKy = @MaHocKy)
          AND (@MaLopHanhChinh IS NULL OR lhp.MaLopHanhChinh = @MaLopHanhChinh)
        ORDER BY lhp.MaHocKy DESC, lhp.MaLopHanhChinh ASC, lhp.ThuTrongTuan ASC, lhp.TietBatDau ASC
      `);
    return result.recordset || [];
  }

  async getChiDanhSachGiangVienCvht({ maHocKy, maLopHanhChinh } = {}) {
    const pool = await getPool();
    const result = await pool
      .request()
      .input('MaHocKy', sql.VarChar(20), maHocKy || null)
      .input('MaLopHanhChinh', sql.VarChar(30), maLopHanhChinh || null)
      .query(`
        SELECT
          lhp.MaHocKy,
          lhp.MaLopHanhChinh,
          lhc.TenLopHanhChinh,
          mh.MaMonHoc,
          mh.TenMonHoc,
          gv.MaNguoiDung AS MaGiangVien,
          gv.HoTen AS TenGiangVien,
          gv.Email AS EmailGiangVien,
          gv.SoDienThoai AS SdtGiangVien,
          cv.MaNguoiDung AS MaCoVanHocTap,
          cv.HoTen AS TenCoVanHocTap,
          cv.Email AS EmailCoVanHocTap,
          cv.SoDienThoai AS SdtCoVanHocTap
        FROM dbo.LopHocPhan lhp
        INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
        LEFT JOIN dbo.LopHanhChinh lhc ON lhc.MaLopHanhChinh = lhp.MaLopHanhChinh
        LEFT JOIN dbo.NguoiDung gv ON gv.MaNguoiDung = lhp.MaGiangVien
        LEFT JOIN dbo.NguoiDung cv ON cv.MaNguoiDung = lhc.MaCoVanHocTap
        WHERE (@MaHocKy IS NULL OR lhp.MaHocKy = @MaHocKy)
          AND (@MaLopHanhChinh IS NULL OR lhp.MaLopHanhChinh = @MaLopHanhChinh)
        ORDER BY gv.HoTen ASC, mh.MaMonHoc ASC
      `);

    const rows = result.recordset || [];
    const gvMap = new Map();
    const cvMap = new Map();

    for (const r of rows) {
      if (r.MaGiangVien) {
        if (!gvMap.has(r.MaGiangVien)) {
          gvMap.set(r.MaGiangVien, {
            MaGiangVien: r.MaGiangVien,
            HoTen: r.TenGiangVien,
            Email: r.EmailGiangVien,
            SoDienThoai: r.SdtGiangVien,
            MonPhuTrach: [],
          });
        }
        gvMap.get(r.MaGiangVien).MonPhuTrach.push({
          MaMonHoc: r.MaMonHoc,
          TenMonHoc: r.TenMonHoc,
          MaLopHanhChinh: r.MaLopHanhChinh,
          MaHocKy: r.MaHocKy,
        });
      }

      if (r.MaCoVanHocTap && !cvMap.has(r.MaCoVanHocTap)) {
        cvMap.set(r.MaCoVanHocTap, {
          MaCoVanHocTap: r.MaCoVanHocTap,
          HoTen: r.TenCoVanHocTap,
          Email: r.EmailCoVanHocTap,
          SoDienThoai: r.SdtCoVanHocTap,
          MaLopHanhChinh: r.MaLopHanhChinh,
          TenLopHanhChinh: r.TenLopHanhChinh,
        });
      }
    }

    return {
      danhSachGiangVien: Array.from(gvMap.values()),
      coVanHocTap: Array.from(cvMap.values()),
    };
  }

  async createThongBao({
    tieuDe,
    noiDung,
    loaiThongBao,
    doiTuongNhan,
    maLopHanhChinh,
    maNguoiDang,
  }) {
    const pool = await getPool();
    const transaction = new sql.Transaction(pool);
    await transaction.begin();

    try {
      const insertResult = await new sql.Request(transaction)
        .input('TieuDe', sql.NVarChar(200), tieuDe)
        .input('NoiDung', sql.NVarChar(sql.MAX), noiDung)
        .input('LoaiThongBao', sql.VarChar(30), loaiThongBao)
        .input('DoiTuongNhan', sql.VarChar(30), doiTuongNhan)
        .input('MaLopHanhChinh', sql.VarChar(30), maLopHanhChinh || null)
        .input('MaNguoiDang', sql.VarChar(30), maNguoiDang)
        .query(`
          INSERT INTO dbo.ThongBaoChinhThuc (
            TieuDe, NoiDung, LoaiThongBao, DoiTuongNhan, MaLopHanhChinh, MaNguoiDang
          )
          OUTPUT INSERTED.*
          VALUES (
            @TieuDe, @NoiDung, @LoaiThongBao, @DoiTuongNhan, @MaLopHanhChinh, @MaNguoiDang
          )
        `);

      const created = insertResult.recordset[0];
      const maThongBao = created.MaThongBao;

      if (loaiThongBao === 'ThoiKhoaBieu') {
        if (doiTuongNhan === 'TatCa' || doiTuongNhan === 'SinhVien') {
          await new sql.Request(transaction)
            .input('MaThongBao', sql.Int, maThongBao)
            .input('MaLopHanhChinh', sql.VarChar(30), maLopHanhChinh || null)
            .query(`
              INSERT INTO dbo.PhanHoiThongBao (
                MaThongBao, MaNguoiNhan, VaiTroNguoiGui, MaSinhVien, DaDoc
              )
              SELECT
                @MaThongBao, sv.MaNguoiDung, 'SinhVien', sv.MaSinhVien, 0
              FROM dbo.SinhVien sv
              INNER JOIN dbo.NguoiDung nd ON nd.MaNguoiDung = sv.MaNguoiDung
              WHERE nd.TrangThaiHoatDong = 1
                AND (@MaLopHanhChinh IS NULL OR sv.MaLopHanhChinh = @MaLopHanhChinh)
            `);
        }

        if (doiTuongNhan === 'TatCa' || doiTuongNhan === 'PhuHuynh') {
          await new sql.Request(transaction)
            .input('MaThongBao', sql.Int, maThongBao)
            .input('MaLopHanhChinh', sql.VarChar(30), maLopHanhChinh || null)
            .query(`
              INSERT INTO dbo.PhanHoiThongBao (
                MaThongBao, MaNguoiNhan, VaiTroNguoiGui, MaSinhVien, DaDoc
              )
              SELECT
                @MaThongBao, phsv.MaPhuHuynh, 'PhuHuynh', MIN(sv.MaSinhVien), 0
              FROM dbo.PhuHuynhSinhVien phsv
              INNER JOIN dbo.SinhVien sv ON sv.MaSinhVien = phsv.MaSinhVien
              INNER JOIN dbo.NguoiDung nd ON nd.MaNguoiDung = phsv.MaPhuHuynh
              WHERE nd.TrangThaiHoatDong = 1
                AND (@MaLopHanhChinh IS NULL OR sv.MaLopHanhChinh = @MaLopHanhChinh)
              GROUP BY phsv.MaPhuHuynh
            `);
        }
      }

      if (loaiThongBao === 'DanhSachGiangVienCvht') {
        await new sql.Request(transaction)
          .input('MaThongBao', sql.Int, maThongBao)
          .input('MaLopHanhChinh', sql.VarChar(30), maLopHanhChinh || null)
          .query(`
            INSERT INTO dbo.PhanHoiThongBao (
              MaThongBao, MaNguoiNhan, VaiTroNguoiGui, MaSinhVien, DaDoc
            )
            SELECT DISTINCT
              @MaThongBao, nd.MaNguoiDung, nd.VaiTro, NULL, 0
            FROM dbo.NguoiDung nd
            WHERE nd.TrangThaiHoatDong = 1
              AND (
                (
                  nd.VaiTro = 'GiangVien'
                  AND EXISTS (
                    SELECT 1 FROM dbo.LopHocPhan lhp
                    WHERE lhp.MaGiangVien = nd.MaNguoiDung
                      AND (@MaLopHanhChinh IS NULL OR lhp.MaLopHanhChinh = @MaLopHanhChinh)
                  )
                )
                OR
                (
                  nd.VaiTro = 'CoVanHocTap'
                  AND EXISTS (
                    SELECT 1 FROM dbo.LopHanhChinh lhc
                    WHERE lhc.MaCoVanHocTap = nd.MaNguoiDung
                      AND (@MaLopHanhChinh IS NULL OR lhc.MaLopHanhChinh = @MaLopHanhChinh)
                  )
                )
              )
          `);
      }

      await transaction.commit();
      return created;
    } catch (err) {
      await transaction.rollback();
      throw err;
    }
  }

  async getAllForPhongDaoTao({ loaiThongBao, maLopHanhChinh } = {}) {
    const pool = await getPool();
    const result = await pool
      .request()
      .input('LoaiThongBao', sql.VarChar(30), loaiThongBao || null)
      .input('MaLopHanhChinh', sql.VarChar(30), maLopHanhChinh || null)
      .query(`
        SELECT
          tb.*,
          lhc.TenLopHanhChinh,
          nd.HoTen AS NguoiDang,
          COUNT(phtb.MaPhanHoi) AS TongNguoiNhan,
          SUM(CASE WHEN phtb.DaDoc = 1 THEN 1 ELSE 0 END) AS SoDaDoc,
          SUM(CASE WHEN phtb.NoiDungPhanHoi IS NOT NULL AND LEN(LTRIM(RTRIM(phtb.NoiDungPhanHoi))) > 0 THEN 1 ELSE 0 END) AS SoDaPhanHoi
        FROM dbo.ThongBaoChinhThuc tb
        INNER JOIN dbo.NguoiDung nd ON nd.MaNguoiDung = tb.MaNguoiDang
        LEFT JOIN dbo.LopHanhChinh lhc ON lhc.MaLopHanhChinh = tb.MaLopHanhChinh
        LEFT JOIN dbo.PhanHoiThongBao phtb ON phtb.MaThongBao = tb.MaThongBao
        WHERE tb.LoaiThongBao IN ('ThoiKhoaBieu', 'DanhSachGiangVienCvht')
          AND (@LoaiThongBao IS NULL OR tb.LoaiThongBao = @LoaiThongBao)
          AND (@MaLopHanhChinh IS NULL OR tb.MaLopHanhChinh = @MaLopHanhChinh)
        GROUP BY
          tb.MaThongBao, tb.TieuDe, tb.NoiDung, tb.LoaiThongBao,
          tb.DoiTuongNhan, tb.MaLopHanhChinh, tb.MaNguoiDang, tb.NgayDang,
          lhc.TenLopHanhChinh, nd.HoTen
        ORDER BY tb.NgayDang DESC
      `);
    return result.recordset || [];
  }

  async getChiTietTheoDoi(maThongBao) {
    const pool = await getPool();
    const result = await pool
      .request()
      .input('MaThongBao', sql.Int, maThongBao)
      .query(`
        SELECT
          phtb.MaPhanHoi,
          phtb.MaThongBao,
          phtb.MaNguoiNhan,
          nd.HoTen AS HoTenNguoiNhan,
          nd.SoDienThoai,
          nd.Email,
          phtb.VaiTroNguoiGui,
          phtb.MaSinhVien,
          nd_sv.HoTen AS HoTenSinhVien,
          sv.MaLopHanhChinh,
          phsv.MoiQuanHe,
          phsv.LaLienHeChinh,
          phtb.DaDoc,
          phtb.NgayDoc,
          phtb.NoiDungPhanHoi,
          phtb.NgayPhanHoi
        FROM dbo.PhanHoiThongBao phtb
        INNER JOIN dbo.NguoiDung nd ON nd.MaNguoiDung = phtb.MaNguoiNhan
        LEFT JOIN dbo.SinhVien sv ON sv.MaSinhVien = phtb.MaSinhVien
        LEFT JOIN dbo.NguoiDung nd_sv ON nd_sv.MaNguoiDung = sv.MaNguoiDung
        LEFT JOIN dbo.PhuHuynhSinhVien phsv
          ON phsv.MaPhuHuynh = phtb.MaNguoiNhan AND phsv.MaSinhVien = phtb.MaSinhVien
        WHERE phtb.MaThongBao = @MaThongBao
        ORDER BY phtb.DaDoc ASC, phtb.VaiTroNguoiGui ASC, nd.HoTen ASC
      `);
    return result.recordset || [];
  }

  async getForSinhVien(mssv) {
    const pool = await getPool();
    const result = await pool
      .request()
      .input('MaSinhVien', sql.VarChar(20), mssv)
      .query(`
        SELECT
          tb.MaThongBao,
          tb.TieuDe,
          tb.NoiDung,
          tb.LoaiThongBao,
          tb.DoiTuongNhan,
          tb.MaLopHanhChinh,
          lhc.TenLopHanhChinh,
          tb.MaNguoiDang,
          nd_dang.HoTen AS NguoiDang,
          tb.NgayDang,
          ISNULL(phtb.DaDoc, 0) AS DaDoc,
          phtb.NgayDoc,
          phtb.NoiDungPhanHoi,
          phtb.NgayPhanHoi
        FROM dbo.SinhVien sv
        INNER JOIN dbo.LopHanhChinh lhc ON lhc.MaLopHanhChinh = sv.MaLopHanhChinh
        INNER JOIN dbo.ThongBaoChinhThuc tb
          ON tb.LoaiThongBao = 'ThoiKhoaBieu'
         AND tb.DoiTuongNhan IN ('TatCa', 'SinhVien')
         AND (tb.MaLopHanhChinh IS NULL OR tb.MaLopHanhChinh = sv.MaLopHanhChinh)
        INNER JOIN dbo.NguoiDung nd_dang ON nd_dang.MaNguoiDung = tb.MaNguoiDang
        LEFT JOIN dbo.PhanHoiThongBao phtb
          ON phtb.MaThongBao = tb.MaThongBao
         AND phtb.MaNguoiNhan = sv.MaNguoiDung
        WHERE sv.MaSinhVien = @MaSinhVien
        ORDER BY tb.NgayDang DESC
      `);
    return result.recordset || [];
  }

  async getForGiangVienOrCvht(maNguoiDung) {
    const pool = await getPool();
    const result = await pool
      .request()
      .input('MaNguoiDung', sql.VarChar(30), maNguoiDung)
      .query(`
        SELECT
          tb.MaThongBao,
          tb.TieuDe,
          tb.NoiDung,
          tb.LoaiThongBao,
          tb.DoiTuongNhan,
          tb.MaLopHanhChinh,
          lhc.TenLopHanhChinh,
          tb.MaNguoiDang,
          nd_dang.HoTen AS NguoiDang,
          tb.NgayDang,
          ISNULL(phtb.DaDoc, 0) AS DaDoc,
          phtb.NgayDoc,
          phtb.NoiDungPhanHoi,
          phtb.NgayPhanHoi
        FROM dbo.ThongBaoChinhThuc tb
        INNER JOIN dbo.NguoiDung nd_dang ON nd_dang.MaNguoiDung = tb.MaNguoiDang
        LEFT JOIN dbo.LopHanhChinh lhc ON lhc.MaLopHanhChinh = tb.MaLopHanhChinh
        LEFT JOIN dbo.PhanHoiThongBao phtb
          ON phtb.MaThongBao = tb.MaThongBao
         AND phtb.MaNguoiNhan = @MaNguoiDung
        WHERE tb.LoaiThongBao = 'DanhSachGiangVienCvht'
          AND (
            phtb.MaNguoiNhan IS NOT NULL
            OR tb.MaLopHanhChinh IS NULL
            OR EXISTS (
              SELECT 1 FROM dbo.LopHocPhan lhp
              WHERE lhp.MaGiangVien = @MaNguoiDung AND lhp.MaLopHanhChinh = tb.MaLopHanhChinh
            )
            OR EXISTS (
              SELECT 1 FROM dbo.LopHanhChinh lhc2
              WHERE lhc2.MaCoVanHocTap = @MaNguoiDung AND lhc2.MaLopHanhChinh = tb.MaLopHanhChinh
            )
          )
        ORDER BY tb.NgayDang DESC
      `);
    return result.recordset || [];
  }

  async xacNhanVaPhanHoi({
    maThongBao,
    maNguoiNhan,
    vaiTroNguoiGui,
    maSinhVien,
    noiDungPhanHoi,
  }) {
    const pool = await getPool();
    await pool
      .request()
      .input('MaThongBao', sql.Int, maThongBao)
      .input('MaNguoiNhan', sql.VarChar(30), maNguoiNhan)
      .input('VaiTroNguoiGui', sql.VarChar(30), vaiTroNguoiGui)
      .input('MaSinhVien', sql.VarChar(20), maSinhVien || null)
      .input('NoiDungPhanHoi', sql.NVarChar(sql.MAX), noiDungPhanHoi || null)
      .query(`
        MERGE dbo.PhanHoiThongBao AS target
        USING (SELECT @MaThongBao AS MaThongBao, @MaNguoiNhan AS MaNguoiNhan) AS src
        ON (target.MaThongBao = src.MaThongBao AND target.MaNguoiNhan = src.MaNguoiNhan)
        WHEN MATCHED THEN
          UPDATE SET
            DaDoc = 1,
            NgayDoc = ISNULL(target.NgayDoc, SYSDATETIME()),
            NoiDungPhanHoi = CASE
              WHEN @NoiDungPhanHoi IS NOT NULL AND LEN(LTRIM(RTRIM(@NoiDungPhanHoi))) > 0
              THEN @NoiDungPhanHoi
              ELSE target.NoiDungPhanHoi
            END,
            NgayPhanHoi = CASE
              WHEN @NoiDungPhanHoi IS NOT NULL AND LEN(LTRIM(RTRIM(@NoiDungPhanHoi))) > 0
              THEN SYSDATETIME()
              ELSE target.NgayPhanHoi
            END
        WHEN NOT MATCHED THEN
          INSERT (MaThongBao, MaNguoiNhan, VaiTroNguoiGui, MaSinhVien, DaDoc, NgayDoc, NoiDungPhanHoi, NgayPhanHoi)
          VALUES (
            @MaThongBao, @MaNguoiNhan, @VaiTroNguoiGui, @MaSinhVien, 1, SYSDATETIME(),
            @NoiDungPhanHoi,
            CASE WHEN @NoiDungPhanHoi IS NOT NULL AND LEN(LTRIM(RTRIM(@NoiDungPhanHoi))) > 0 THEN SYSDATETIME() ELSE NULL END
          );
      `);
  }

  async resolveStudentUserId(mssv) {
    const pool = await getPool();
    const result = await pool
      .request()
      .input('MaSinhVien', sql.VarChar(20), mssv)
      .query(`SELECT TOP 1 MaNguoiDung FROM dbo.SinhVien WHERE MaSinhVien = @MaSinhVien`);
    return result.recordset?.[0]?.MaNguoiDung || null;
  }
}

module.exports = new ThongBaoRepository();