const db = require('../config/db');
const GiangVienModel = require('../models/giangvienmodel');

async function getPool() {
  if (db.poolPromise) return await db.poolPromise;
  if (typeof db.getPool === 'function') return await db.getPool();
  return db;
}

const sql = db.sql || require('mssql');

class GiangVienRepository {
  async findLecturerByKey(rawKey) {
    const pool = await getPool();
    const res = await pool
      .request()
      .input('Key', sql.VarChar(50), String(rawKey || '').trim())
      .query(`
        SELECT TOP 1 MaNguoiDung, HoTen, VaiTro
        FROM dbo.NguoiDung
        WHERE TrangThaiHoatDong = 1
          AND (MaNguoiDung = @Key OR TenDangNhap = @Key)
      `);
    return res.recordset?.[0] || null;
  }

  async getCoursesByLecturer(maGiangVien) {
    const pool = await getPool();
    const res = await pool
      .request()
      .input('MaGiangVien', sql.VarChar(30), maGiangVien)
      .query(`
        SELECT
          lhp.MaLopHocPhan,
          lhp.MaMonHoc,
          mh.TenMonHoc,
          mh.SoTinChi,
          mh.TyLeGiuaKy AS MacDinhTyLeGK,
          mh.TyLeCuoiKy AS MacDinhTyLeCK,
          lhp.MaHocKy,
          hk.TenHocKy,
          lhp.MaLopHanhChinh,
          lhc.TenLopHanhChinh,
          lhp.TenNhom,
          lhp.PhongHoc,
          lhp.ThuTrongTuan,
          lhp.TietBatDau,
          lhp.SoTiet,
          lhp.LichHoc,
          ISNULL(ts.TyLeGiuaKy, mh.TyLeGiuaKy) AS TyLeGiuaKyApDung,
          ISNULL(ts.TyLeCuoiKy, mh.TyLeCuoiKy) AS TyLeCuoiKyApDung,
          (SELECT COUNT(*) FROM dbo.KetQuaHocTap kq WHERE kq.MaLopHocPhan = lhp.MaLopHocPhan) AS SoSinhVien,
          (SELECT COUNT(*) FROM dbo.BuoiHoc bh WHERE bh.MaLopHocPhan = lhp.MaLopHocPhan) AS SoBuoiHoc
        FROM dbo.LopHocPhan lhp
        INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
        LEFT JOIN dbo.HocKy hk ON hk.MaHocKy = lhp.MaHocKy
        LEFT JOIN dbo.LopHanhChinh lhc ON lhc.MaLopHanhChinh = lhp.MaLopHanhChinh
        LEFT JOIN dbo.CauHinhTrongSoMonHoc ts
          ON ts.MaMonHoc = lhp.MaMonHoc AND ts.MaHocKy = lhp.MaHocKy
        WHERE lhp.MaGiangVien = @MaGiangVien
        ORDER BY lhp.MaHocKy DESC, lhp.MaLopHocPhan ASC
      `);
    return res.recordset || [];
  }

  async getCourseDetail(maLopHocPhan, ngayHoc) {
    const pool = await getPool();
    const [sessionsRes, rosterRes] = await Promise.all([
      pool
        .request()
        .input('MaLopHocPhan', sql.VarChar(30), maLopHocPhan)
        .query(`
          SELECT MaBuoiHoc, MaLopHocPhan, NgayHoc, TietBatDau, SoTiet, NoiDungBuoi
          FROM dbo.BuoiHoc
          WHERE MaLopHocPhan = @MaLopHocPhan
          ORDER BY NgayHoc DESC, MaBuoiHoc DESC
        `),
      pool
        .request()
        .input('MaLopHocPhan', sql.VarChar(30), maLopHocPhan)
        .input('NgayHoc', sql.Date, ngayHoc)
        .query(`
          WITH TongBuoi AS (
            SELECT COUNT(DISTINCT MaBuoiHoc) AS TongSoBuoi
            FROM dbo.BuoiHoc
            WHERE MaLopHocPhan = @MaLopHocPhan
          ),
          BuoiCuaNgay AS (
            SELECT TOP 1 MaBuoiHoc
            FROM dbo.BuoiHoc
            WHERE MaLopHocPhan = @MaLopHocPhan AND NgayHoc = @NgayHoc
            ORDER BY MaBuoiHoc DESC
          )
          SELECT
            kq.MaKetQua,
            kq.MaSinhVien,
            nd.HoTen AS HoTenSinhVien,
            sv.MaLopHanhChinh,
            mh.MaMonHoc,
            mh.TenMonHoc,
            mh.SoTinChi,
            lhp.MaHocKy,
            ISNULL(ts.TyLeGiuaKy, ISNULL(kq.TyLeGiuaKyApDung, mh.TyLeGiuaKy)) AS TyLeGiuaKy,
            ISNULL(ts.TyLeCuoiKy, ISNULL(kq.TyLeCuoiKyApDung, mh.TyLeCuoiKy)) AS TyLeCuoiKy,
            kq.DiemGiuaKy,
            kq.DiemCuoiKy,
            kq.DiemTongKet,
            kq.DiemChu,
            kq.DiemHe4,
            kq.TrangThaiMon,
            ISNULL(tb.TongSoBuoi, 0) AS TongSoBuoi,
            SUM(CASE WHEN dd.TrangThai = 'CoMat' THEN 1 ELSE 0 END) AS SoBuoiCoMat,
            SUM(CASE WHEN dd.TrangThai = 'DiTre' THEN 1 ELSE 0 END) AS SoBuoiDiTre,
            SUM(CASE WHEN dd.TrangThai = 'VangCoPhep' THEN 1 ELSE 0 END) AS SoBuoiVangCoPhep,
            SUM(CASE WHEN dd.TrangThai = 'VangKhongPhep' THEN 1 ELSE 0 END) AS SoBuoiVangKhongPhep,
            SUM(CASE WHEN dd.TrangThai IN ('VangKhongPhep', 'VangCoPhep') THEN 1 ELSE 0 END) AS TongBuoiNghi,
            MAX(CASE WHEN bcn.MaBuoiHoc IS NOT NULL AND dd.MaBuoiHoc = bcn.MaBuoiHoc THEN dd.TrangThai ELSE NULL END) AS TrangThaiNgayChon,
            MAX(CASE WHEN bcn.MaBuoiHoc IS NOT NULL AND dd.MaBuoiHoc = bcn.MaBuoiHoc THEN dd.GhiChu ELSE NULL END) AS GhiChuNgayChon
          FROM dbo.KetQuaHocTap kq
          INNER JOIN dbo.SinhVien sv ON sv.MaSinhVien = kq.MaSinhVien
          INNER JOIN dbo.NguoiDung nd ON nd.MaNguoiDung = sv.MaNguoiDung
          INNER JOIN dbo.LopHocPhan lhp ON lhp.MaLopHocPhan = kq.MaLopHocPhan
          INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
          LEFT JOIN dbo.CauHinhTrongSoMonHoc ts
            ON ts.MaMonHoc = lhp.MaMonHoc AND ts.MaHocKy = lhp.MaHocKy
          CROSS JOIN TongBuoi tb
          OUTER APPLY (SELECT MaBuoiHoc FROM BuoiCuaNgay) bcn
          LEFT JOIN dbo.BuoiHoc bh ON bh.MaLopHocPhan = lhp.MaLopHocPhan
          LEFT JOIN dbo.ChiTietDiemDanh dd
            ON dd.MaBuoiHoc = bh.MaBuoiHoc AND dd.MaSinhVien = kq.MaSinhVien
          WHERE kq.MaLopHocPhan = @MaLopHocPhan
          GROUP BY
            kq.MaKetQua, kq.MaSinhVien, nd.HoTen, sv.MaLopHanhChinh,
            mh.MaMonHoc, mh.TenMonHoc, mh.SoTinChi, lhp.MaHocKy,
            ts.TyLeGiuaKy, ts.TyLeCuoiKy, kq.TyLeGiuaKyApDung, kq.TyLeCuoiKyApDung,
            mh.TyLeGiuaKy, mh.TyLeCuoiKy,
            kq.DiemGiuaKy, kq.DiemCuoiKy, kq.DiemTongKet, kq.DiemChu, kq.DiemHe4, kq.TrangThaiMon,
            tb.TongSoBuoi, bcn.MaBuoiHoc
          ORDER BY kq.MaSinhVien ASC
        `),
    ]);

    return {
      sessions: sessionsRes.recordset || [],
      students: (rosterRes.recordset || []).map((row) => ({
        ...row,
        TrangThaiChuyenCan: GiangVienModel.computeAttendanceStatus({
          tongSoBuoi: row.TongSoBuoi,
          vangKhongPhep: row.SoBuoiVangKhongPhep,
          vangCoPhep: row.SoBuoiVangCoPhep,
          diTre: row.SoBuoiDiTre,
        }),
      })),
    };
  }

  async saveAttendance({ maLopHocPhan, ngayHoc, noiDungBuoi, records }) {
    const pool = await getPool();
    const tx = new sql.Transaction(pool);
    await tx.begin();

    try {
      const lhpRes = await new sql.Request(tx)
        .input('MaLopHocPhan', sql.VarChar(30), maLopHocPhan)
        .query(`
          SELECT TOP 1 TietBatDau, SoTiet
          FROM dbo.LopHocPhan
          WHERE MaLopHocPhan = @MaLopHocPhan
        `);

      if (!lhpRes.recordset?.length) {
        await tx.rollback();
        return { notFound: true };
      }

      const lhp = lhpRes.recordset[0];
      const existingSession = await new sql.Request(tx)
        .input('MaLopHocPhan', sql.VarChar(30), maLopHocPhan)
        .input('NgayHoc', sql.Date, ngayHoc)
        .query(`
          SELECT TOP 1 MaBuoiHoc
          FROM dbo.BuoiHoc
          WHERE MaLopHocPhan = @MaLopHocPhan AND NgayHoc = @NgayHoc
          ORDER BY MaBuoiHoc DESC
        `);

      let maBuoiHoc = existingSession.recordset?.[0]?.MaBuoiHoc;
      if (!maBuoiHoc) {
        const inserted = await new sql.Request(tx)
          .input('MaLopHocPhan', sql.VarChar(30), maLopHocPhan)
          .input('NgayHoc', sql.Date, ngayHoc)
          .input('TietBatDau', sql.Int, lhp.TietBatDau)
          .input('SoTiet', sql.Int, lhp.SoTiet)
          .input('NoiDungBuoi', sql.NVarChar(255), noiDungBuoi)
          .query(`
            INSERT INTO dbo.BuoiHoc (MaLopHocPhan, NgayHoc, TietBatDau, SoTiet, NoiDungBuoi)
            OUTPUT INSERTED.MaBuoiHoc
            VALUES (@MaLopHocPhan, @NgayHoc, @TietBatDau, @SoTiet, @NoiDungBuoi)
          `);
        maBuoiHoc = inserted.recordset[0].MaBuoiHoc;
      } else if (noiDungBuoi) {
        await new sql.Request(tx)
          .input('MaBuoiHoc', sql.Int, maBuoiHoc)
          .input('NoiDungBuoi', sql.NVarChar(255), noiDungBuoi)
          .query(`
            UPDATE dbo.BuoiHoc
            SET NoiDungBuoi = @NoiDungBuoi
            WHERE MaBuoiHoc = @MaBuoiHoc
          `);
      }

      const allowedStatuses = new Set([
        'CoMat',
        'VangCoPhep',
        'VangKhongPhep',
        'DiTre',
      ]);

      for (const r of records) {
        const maSinhVien = String(r.MaSinhVien || r.maSinhVien || '').trim();
        if (!maSinhVien) continue;
        const rawStatus = String(r.TrangThai || r.trangThai || 'CoMat').trim();
        const trangThai = allowedStatuses.has(rawStatus) ? rawStatus : 'CoMat';
        const ghiChu = r.GhiChu ?? r.ghiChu ?? null;

        await new sql.Request(tx)
          .input('MaBuoiHoc', sql.Int, maBuoiHoc)
          .input('MaSinhVien', sql.VarChar(20), maSinhVien)
          .input('TrangThai', sql.VarChar(20), trangThai)
          .input(
            'GhiChu',
            sql.NVarChar(255),
            ghiChu ? String(ghiChu).trim() : null
          )
          .query(`
            MERGE dbo.ChiTietDiemDanh AS target
            USING (SELECT @MaBuoiHoc AS MaBuoiHoc, @MaSinhVien AS MaSinhVien) AS src
            ON (target.MaBuoiHoc = src.MaBuoiHoc AND target.MaSinhVien = src.MaSinhVien)
            WHEN MATCHED THEN
              UPDATE SET
                TrangThai = @TrangThai,
                GhiChu = @GhiChu,
                NgayCapNhat = SYSDATETIME()
            WHEN NOT MATCHED THEN
              INSERT (MaBuoiHoc, MaSinhVien, TrangThai, GhiChu, NgayCapNhat)
              VALUES (@MaBuoiHoc, @MaSinhVien, @TrangThai, @GhiChu, SYSDATETIME());
          `);
      }

      await tx.commit();
      return { maBuoiHoc };
    } catch (err) {
      await tx.rollback();
      throw err;
    }
  }

  async saveGrades({ maLopHocPhan, grades }) {
    const pool = await getPool();
    const tx = new sql.Transaction(pool);
    await tx.begin();

    try {
      const infoRes = await new sql.Request(tx)
        .input('MaLopHocPhan', sql.VarChar(30), maLopHocPhan)
        .query(`
          SELECT TOP 1
            lhp.MaLopHocPhan,
            lhp.MaMonHoc,
            lhp.MaHocKy,
            ISNULL(ts.TyLeGiuaKy, mh.TyLeGiuaKy) AS TyLeGK,
            ISNULL(ts.TyLeCuoiKy, mh.TyLeCuoiKy) AS TyLeCK
          FROM dbo.LopHocPhan lhp
          INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
          LEFT JOIN dbo.CauHinhTrongSoMonHoc ts
            ON ts.MaMonHoc = lhp.MaMonHoc AND ts.MaHocKy = lhp.MaHocKy
          WHERE lhp.MaLopHocPhan = @MaLopHocPhan
        `);

      if (!infoRes.recordset?.length) {
        await tx.rollback();
        return { notFound: true };
      }

      const {
        MaHocKy: maHocKy,
        TyLeGK: tyLeGK,
        TyLeCK: tyLeCK,
      } = infoRes.recordset[0];
      const affectedStudents = new Set();

      for (const item of grades) {
        const maSinhVien = String(
          item.MaSinhVien || item.maSinhVien || ''
        ).trim();
        if (!maSinhVien) continue;

        const calc = GiangVienModel.calculateGradeRecord({
          rawGk: item.DiemGiuaKy ?? item.diemGiuaKy,
          rawCk: item.DiemCuoiKy ?? item.diemCuoiKy,
          tyLeGK,
          tyLeCK,
        });

        if (calc.error) {
          await tx.rollback();
          return { invalidScoreStudent: maSinhVien, message: calc.error };
        }

        await new sql.Request(tx)
          .input('MaLopHocPhan', sql.VarChar(30), maLopHocPhan)
          .input('MaSinhVien', sql.VarChar(20), maSinhVien)
          .input('TyLeGK', sql.Int, tyLeGK)
          .input('TyLeCK', sql.Int, tyLeCK)
          .input('DiemGiuaKy', sql.Decimal(4, 2), calc.gk)
          .input('DiemCuoiKy', sql.Decimal(4, 2), calc.ck)
          .input('DiemTongKet', sql.Decimal(4, 2), calc.diemTongKet)
          .input('DiemChu', sql.VarChar(5), calc.diemChu)
          .input('DiemHe4', sql.Decimal(3, 2), calc.diemHe4)
          .input('TrangThaiMon', sql.VarChar(30), calc.trangThaiMon)
          .query(`
            UPDATE dbo.KetQuaHocTap
            SET
              TyLeGiuaKyApDung = @TyLeGK,
              TyLeCuoiKyApDung = @TyLeCK,
              DiemGiuaKy = @DiemGiuaKy,
              DiemCuoiKy = @DiemCuoiKy,
              DiemTongKet = @DiemTongKet,
              DiemChu = @DiemChu,
              DiemHe4 = @DiemHe4,
              TrangThaiMon = @TrangThaiMon,
              NgayCapNhat = SYSDATETIME()
            WHERE MaLopHocPhan = @MaLopHocPhan AND MaSinhVien = @MaSinhVien
          `);

        affectedStudents.add(maSinhVien);
      }

      for (const maSinhVien of affectedStudents) {
        await this._recalculateSemesterSummary(tx, maSinhVien, maHocKy);
      }

      await tx.commit();
      return { success: true };
    } catch (err) {
      await tx.rollback();
      throw err;
    }
  }

  async _recalculateSemesterSummary(tx, maSinhVien, maHocKy) {
    const semCoursesRes = await new sql.Request(tx)
      .input('MaSinhVien', sql.VarChar(20), maSinhVien)
      .input('MaHocKy', sql.VarChar(20), maHocKy)
      .query(`
        SELECT mh.SoTinChi, kq.DiemHe4, kq.TrangThaiMon
        FROM dbo.KetQuaHocTap kq
        INNER JOIN dbo.LopHocPhan lhp ON lhp.MaLopHocPhan = kq.MaLopHocPhan
        INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
        WHERE kq.MaSinhVien = @MaSinhVien AND lhp.MaHocKy = @MaHocKy
      `);

    const rows = semCoursesRes.recordset || [];
    let tcDangKy = 0;
    let tcDatKy = 0;
    let tcNoKy = 0;
    let tongDiemHe4xTc = 0;
    let tcTinhGpa = 0;

    for (const r of rows) {
      const tc = Number(r.SoTinChi || 0);
      tcDangKy += tc;
      if (r.TrangThaiMon === 'Dat' && r.DiemHe4 !== null) {
        tcDatKy += tc;
        tongDiemHe4xTc += Number(r.DiemHe4) * tc;
        tcTinhGpa += tc;
      } else if (r.TrangThaiMon === 'RotMon') {
        tcNoKy += tc;
        tcTinhGpa += tc;
      }
    }

    const gpa =
      tcTinhGpa > 0 ? Number((tongDiemHe4xTc / tcTinhGpa).toFixed(2)) : 0.0;

    const cumRes = await new sql.Request(tx)
      .input('MaSinhVien', sql.VarChar(20), maSinhVien)
      .input('MaHocKy', sql.VarChar(20), maHocKy)
      .query(`
        SELECT mh.SoTinChi, kq.DiemHe4, kq.TrangThaiMon
        FROM dbo.KetQuaHocTap kq
        INNER JOIN dbo.LopHocPhan lhp ON lhp.MaLopHocPhan = kq.MaLopHocPhan
        INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
        WHERE kq.MaSinhVien = @MaSinhVien AND lhp.MaHocKy <= @MaHocKy
      `);

    let tcTichLuy = 0;
    let cumPts = 0;
    let cumTc = 0;

    for (const c of cumRes.recordset || []) {
      const tc = Number(c.SoTinChi || 0);
      if (c.TrangThaiMon === 'Dat' && c.DiemHe4 !== null) {
        tcTichLuy += tc;
        cumPts += Number(c.DiemHe4) * tc;
        cumTc += tc;
      } else if (c.TrangThaiMon === 'RotMon') {
        cumTc += tc;
      }
    }

    const cpa = cumTc > 0 ? Number((cumPts / cumTc).toFixed(2)) : 0.0;
    const xepLoai = GiangVienModel.classifyAcademicRank(cpa);

    await new sql.Request(tx)
      .input('MaSinhVien', sql.VarChar(20), maSinhVien)
      .input('MaHocKy', sql.VarChar(20), maHocKy)
      .input('SoTinChiDangKy', sql.Int, tcDangKy)
      .input('SoTinChiDat', sql.Int, tcDatKy)
      .input('SoTinChiNo', sql.Int, tcNoKy)
      .input('SoTinChiTichLuy', sql.Int, tcTichLuy)
      .input('DiemGPA', sql.Decimal(4, 2), gpa)
      .input('DiemCPA', sql.Decimal(4, 2), cpa)
      .input('XepLoaiHocLuc', sql.NVarChar(50), xepLoai)
      .query(`
        MERGE dbo.TongKetHocKy AS target
        USING (SELECT @MaSinhVien AS MaSinhVien, @MaHocKy AS MaHocKy) AS src
        ON (target.MaSinhVien = src.MaSinhVien AND target.MaHocKy = src.MaHocKy)
        WHEN MATCHED THEN
          UPDATE SET
            SoTinChiDangKy = @SoTinChiDangKy,
            SoTinChiDat = @SoTinChiDat,
            SoTinChiNo = @SoTinChiNo,
            SoTinChiTichLuy = @SoTinChiTichLuy,
            DiemGPA = @DiemGPA,
            DiemCPA = @DiemCPA,
            XepLoaiHocLuc = @XepLoaiHocLuc
        WHEN NOT MATCHED THEN
          INSERT (
            MaSinhVien, MaHocKy, SoTinChiDangKy, SoTinChiDat,
            SoTinChiNo, SoTinChiTichLuy, DiemGPA, DiemCPA, XepLoaiHocLuc
          )
          VALUES (
            @MaSinhVien, @MaHocKy, @SoTinChiDangKy, @SoTinChiDat,
            @SoTinChiNo, @SoTinChiTichLuy, @DiemGPA, @DiemCPA, @XepLoaiHocLuc
          );
      `);
  }
  async getCourseDetail(maLopHocPhan, ngayHoc, maGiangVien = null) {
    const pool = await getPool();

    if (maGiangVien) {
      const checkRes = await pool
        .request()
        .input('MaLopHocPhan', sql.VarChar(30), maLopHocPhan)
        .query(`
          SELECT TOP 1 MaGiangVien
          FROM dbo.LopHocPhan
          WHERE MaLopHocPhan = @MaLopHocPhan
        `);
      if (!checkRes.recordset?.length) {
        return { notFound: true };
      }
      if (checkRes.recordset[0].MaGiangVien !== maGiangVien) {
        return { forbidden: true };
      }
    }

    const [sessionsRes, rosterRes, sessionRecordsRes] = await Promise.all([
      pool
        .request()
        .input('MaLopHocPhan', sql.VarChar(30), maLopHocPhan)
        .query(`
          SELECT MaBuoiHoc, MaLopHocPhan, NgayHoc, TietBatDau, SoTiet, NoiDungBuoi
          FROM dbo.BuoiHoc
          WHERE MaLopHocPhan = @MaLopHocPhan
          ORDER BY NgayHoc ASC, MaBuoiHoc ASC
        `),
      pool
        .request()
        .input('MaLopHocPhan', sql.VarChar(30), maLopHocPhan)
        .input('NgayHoc', sql.Date, ngayHoc)
        .query(`
          WITH TongBuoi AS (
            SELECT COUNT(DISTINCT MaBuoiHoc) AS TongSoBuoi
            FROM dbo.BuoiHoc
            WHERE MaLopHocPhan = @MaLopHocPhan
          ),
          BuoiCuaNgay AS (
            SELECT TOP 1 MaBuoiHoc
            FROM dbo.BuoiHoc
            WHERE MaLopHocPhan = @MaLopHocPhan AND NgayHoc = @NgayHoc
            ORDER BY MaBuoiHoc DESC
          )
          SELECT
            kq.MaKetQua,
            kq.MaSinhVien,
            nd.HoTen AS HoTenSinhVien,
            sv.MaLopHanhChinh,
            mh.MaMonHoc,
            mh.TenMonHoc,
            mh.SoTinChi,
            lhp.MaHocKy,
            ISNULL(ts.TyLeGiuaKy, ISNULL(kq.TyLeGiuaKyApDung, mh.TyLeGiuaKy)) AS TyLeGiuaKy,
            ISNULL(ts.TyLeCuoiKy, ISNULL(kq.TyLeCuoiKyApDung, mh.TyLeCuoiKy)) AS TyLeCuoiKy,
            kq.DiemGiuaKy,
            kq.DiemCuoiKy,
            kq.DiemTongKet,
            kq.DiemChu,
            kq.DiemHe4,
            kq.TrangThaiMon,
            ISNULL(tb.TongSoBuoi, 0) AS TongSoBuoi,
            SUM(CASE WHEN dd.TrangThai = 'CoMat' THEN 1 ELSE 0 END) AS SoBuoiCoMat,
            SUM(CASE WHEN dd.TrangThai = 'DiTre' THEN 1 ELSE 0 END) AS SoBuoiDiTre,
            SUM(CASE WHEN dd.TrangThai = 'VangCoPhep' THEN 1 ELSE 0 END) AS SoBuoiVangCoPhep,
            SUM(CASE WHEN dd.TrangThai = 'VangKhongPhep' THEN 1 ELSE 0 END) AS SoBuoiVangKhongPhep,
            SUM(CASE WHEN dd.TrangThai IN ('VangKhongPhep', 'VangCoPhep') THEN 1 ELSE 0 END) AS TongBuoiNghi,
            MAX(CASE WHEN bcn.MaBuoiHoc IS NOT NULL AND dd.MaBuoiHoc = bcn.MaBuoiHoc THEN dd.TrangThai ELSE NULL END) AS TrangThaiNgayChon,
            MAX(CASE WHEN bcn.MaBuoiHoc IS NOT NULL AND dd.MaBuoiHoc = bcn.MaBuoiHoc THEN dd.GhiChu ELSE NULL END) AS GhiChuNgayChon
          FROM dbo.KetQuaHocTap kq
          INNER JOIN dbo.SinhVien sv ON sv.MaSinhVien = kq.MaSinhVien
          INNER JOIN dbo.NguoiDung nd ON nd.MaNguoiDung = sv.MaNguoiDung
          INNER JOIN dbo.LopHocPhan lhp ON lhp.MaLopHocPhan = kq.MaLopHocPhan
          INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
          LEFT JOIN dbo.CauHinhTrongSoMonHoc ts
            ON ts.MaMonHoc = lhp.MaMonHoc AND ts.MaHocKy = lhp.MaHocKy
          CROSS JOIN TongBuoi tb
          OUTER APPLY (SELECT MaBuoiHoc FROM BuoiCuaNgay) bcn
          LEFT JOIN dbo.BuoiHoc bh ON bh.MaLopHocPhan = lhp.MaLopHocPhan
          LEFT JOIN dbo.ChiTietDiemDanh dd
            ON dd.MaBuoiHoc = bh.MaBuoiHoc AND dd.MaSinhVien = kq.MaSinhVien
          WHERE kq.MaLopHocPhan = @MaLopHocPhan
          GROUP BY
            kq.MaKetQua, kq.MaSinhVien, nd.HoTen, sv.MaLopHanhChinh,
            mh.MaMonHoc, mh.TenMonHoc, mh.SoTinChi, lhp.MaHocKy,
            ts.TyLeGiuaKy, ts.TyLeCuoiKy, kq.TyLeGiuaKyApDung, kq.TyLeCuoiKyApDung,
            mh.TyLeGiuaKy, mh.TyLeCuoiKy,
            kq.DiemGiuaKy, kq.DiemCuoiKy, kq.DiemTongKet, kq.DiemChu, kq.DiemHe4, kq.TrangThaiMon,
            tb.TongSoBuoi, bcn.MaBuoiHoc
          ORDER BY kq.MaSinhVien ASC
        `),
      pool
        .request()
        .input('MaLopHocPhan', sql.VarChar(30), maLopHocPhan)
        .query(`
          SELECT
            bh.MaBuoiHoc,
            bh.NgayHoc,
            bh.NoiDungBuoi,
            ct.MaSinhVien,
            ct.TrangThai,
            ct.GhiChu
          FROM dbo.BuoiHoc bh
          LEFT JOIN dbo.ChiTietDiemDanh ct ON ct.MaBuoiHoc = bh.MaBuoiHoc
          WHERE bh.MaLopHocPhan = @MaLopHocPhan
          ORDER BY bh.NgayHoc ASC, bh.MaBuoiHoc ASC
        `),
    ]);

    const sessions = sessionsRes.recordset || [];
    const byStudent = new Map();
    for (const r of sessionRecordsRes.recordset || []) {
      if (!r.MaSinhVien) continue;
      if (!byStudent.has(r.MaSinhVien)) {
        byStudent.set(r.MaSinhVien, new Map());
      }
      byStudent.get(r.MaSinhVien).set(r.MaBuoiHoc, {
        MaBuoiHoc: r.MaBuoiHoc,
        NgayHoc: r.NgayHoc,
        TrangThai: r.TrangThai,
        GhiChu: r.GhiChu || '',
      });
    }

    return {
      sessions,
      students: (rosterRes.recordset || []).map((row) => {
        const studentMap = byStudent.get(row.MaSinhVien) || new Map();
        const chiTietCacBuoi = sessions.map((s, idx) => {
          const found = studentMap.get(s.MaBuoiHoc);
          return {
            BuoiSo: idx + 1,
            MaBuoiHoc: s.MaBuoiHoc,
            NgayHoc: s.NgayHoc,
            TrangThai: found ? found.TrangThai : 'ChuaDiemDanh',
            GhiChu: found ? found.GhiChu : '',
          };
        });

        return {
          ...row,
          ChiTietCacBuoi: chiTietCacBuoi,
          TrangThaiChuyenCan: GiangVienModel.computeAttendanceStatus({
            tongSoBuoi: row.TongSoBuoi,
            vangKhongPhep: row.SoBuoiVangKhongPhep,
            vangCoPhep: row.SoBuoiVangCoPhep,
            diTre: row.SoBuoiDiTre,
          }),
        };
      }),
    };
  }
}

module.exports = new GiangVienRepository();