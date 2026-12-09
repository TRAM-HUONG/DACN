const db = require('../config/db');
const sql = db.sql || require('mssql/msnodesqlv8');

async function getDbPool() {
  if (typeof db.getPool === 'function') {
    return await db.getPool();
  }
  if (db.poolPromise) {
    return await db.poolPromise;
  }
  return await db;
}

function formatThuLabel(thu) {
  const n = Number(thu);
  if (n === 8) return 'Chủ nhật';
  if (n >= 2 && n <= 7) return `Thứ ${n}`;
  return String(thu || '');
}

class HocKyTrongSoRepository {
  async ensureSchema() {
    const pool = await getDbPool();

    await pool.request().query(`
      IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'ThoiKhoaBieuLHP' AND schema_id = SCHEMA_ID('dbo'))
      BEGIN
        CREATE TABLE dbo.ThoiKhoaBieuLHP (
          MaLich INT IDENTITY(1,1) PRIMARY KEY,
          MaLopHocPhan VARCHAR(30) NOT NULL,
          ThuTrongTuan INT NOT NULL,
          TietBatDau INT NOT NULL,
          SoTiet INT NOT NULL DEFAULT 2,
          PhongHoc NVARCHAR(50) NULL,
          GhiChu NVARCHAR(255) NULL,
          CONSTRAINT FK_TKB_LHP FOREIGN KEY (MaLopHocPhan) REFERENCES dbo.LopHocPhan(MaLopHocPhan)
        );
      END;
    `);

    await pool.request().query(`
      INSERT INTO dbo.ThoiKhoaBieuLHP (
        MaLopHocPhan, ThuTrongTuan, TietBatDau, SoTiet, PhongHoc, GhiChu
      )
      SELECT
        lhp.MaLopHocPhan,
        CASE
          WHEN TRY_CAST(lhp.ThuTrongTuan AS INT) IS NOT NULL THEN TRY_CAST(lhp.ThuTrongTuan AS INT)
          WHEN lhp.ThuTrongTuan LIKE N'%Chủ nhật%' THEN 8
          WHEN PATINDEX(N'%[2-7]%', ISNULL(lhp.ThuTrongTuan, N'')) > 0
            THEN CAST(SUBSTRING(lhp.ThuTrongTuan, PATINDEX(N'%[2-7]%', lhp.ThuTrongTuan), 1) AS INT)
          ELSE 2
        END AS ThuSo,
        lhp.TietBatDau,
        COALESCE(lhp.SoTiet, 2),
        lhp.PhongHoc,
        lhp.LichHoc
      FROM dbo.LopHocPhan lhp
      WHERE lhp.TietBatDau IS NOT NULL
        AND NOT EXISTS (
          SELECT 1
          FROM dbo.ThoiKhoaBieuLHP tkb
          WHERE tkb.MaLopHocPhan = lhp.MaLopHocPhan
        );
    `);
  }

  async getOverview({
    maNganh = '',
    maLopHanhChinh = '',
    maHocKy = '',
    search = '',
  } = {}) {
    await this.ensureSchema();
    const pool = await getDbPool();

    const majorsRes = await pool.request().query(`
      SELECT MaNganh, MaKhoa, TenNganh
      FROM dbo.NganhHoc
      ORDER BY MaNganh ASC
    `);

    const semestersRes = await pool.request().query(`
      SELECT
        MaHocKy,
        TenHocKy,
        NamHoc,
        CONVERT(VARCHAR(10), NgayBatDau, 23) AS NgayBatDau,
        CONVERT(VARCHAR(10), NgayKetThuc, 23) AS NgayKetThuc,
        TrangThaiHocKy,
        CASE WHEN TrangThaiHocKy = N'DangDienRa' THEN CAST(1 AS BIT) ELSE CAST(0 AS BIT) END AS LaHocKyHienHanh,
        CASE WHEN TrangThaiHocKy = N'DaKetThuc' THEN CAST(0 AS BIT) ELSE CAST(1 AS BIT) END AS TrangThaiHoatDong
      FROM dbo.HocKy
      ORDER BY
        CASE TrangThaiHocKy
          WHEN N'DangDienRa' THEN 1
          WHEN N'SapDienRa' THEN 2
          ELSE 3
        END ASC,
        NamHoc DESC,
        MaHocKy DESC
    `);

    const activeSemester =
      semestersRes.recordset.find(
        (s) => s.MaHocKy === maHocKy || s.TrangThaiHocKy === 'DangDienRa'
      ) ||
      semestersRes.recordset[0] ||
      null;

    const targetSemester =
      maHocKy && maHocKy.trim() !== ''
        ? maHocKy.trim()
        : activeSemester
          ? activeSemester.MaHocKy
          : '';

    const selectedSemesterObj =
      semestersRes.recordset.find((s) => s.MaHocKy === targetSemester) || null;
    const isSemesterLocked =
      selectedSemesterObj?.TrangThaiHocKy === 'DaKetThuc';

    const weightsReq = pool.request();
    let weightsSql = `
      SELECT
        ch.MaCauHinh AS MaTrongSo,
        ch.MaHocKy,
        hk.TenHocKy,
        ch.MaMonHoc,
        mh.TenMonHoc,
        ISNULL((
          SELECT STRING_AGG(ctk.MaNganh, ', ')
          FROM dbo.ChuongTrinhKhung ctk
          WHERE ctk.MaMonHoc = ch.MaMonHoc
        ), N'') AS DanhSachMaNganh,
        CAST(0 AS DECIMAL(5,2)) AS TrongSoChuyenCan,
        CAST(ch.TyLeGiuaKy AS DECIMAL(5,2)) AS TrongSoGiuaKy,
        CAST(ch.TyLeCuoiKy AS DECIMAL(5,2)) AS TrongSoCuoiKy,
        ch.GhiChu
      FROM dbo.CauHinhTrongSoMonHoc ch
      LEFT JOIN dbo.HocKy hk ON hk.MaHocKy = ch.MaHocKy
      LEFT JOIN dbo.MonHoc mh ON mh.MaMonHoc = ch.MaMonHoc
      WHERE 1 = 1
    `;
    if (targetSemester) {
      weightsReq.input('MaHocKy', sql.VarChar(20), targetSemester);
      weightsSql += ` AND ch.MaHocKy = @MaHocKy`;
    }
    weightsSql += ` ORDER BY ch.MaCauHinh DESC`;
    const weightsRes = await weightsReq.query(weightsSql);

    const classesReq = pool.request();
    let classesSql = `
      SELECT
        lhc.MaLopHanhChinh,
        lhc.TenLopHanhChinh,
        lhc.KhoaHoc,
        lhc.MaNganh,
        nh.TenNganh,
        lhc.MaCoVanHocTap,
        cv.HoTen AS TenCoVanHocTap,
        cv.TenDangNhap AS TaiKhoanCoVan
      FROM dbo.LopHanhChinh lhc
      LEFT JOIN dbo.NganhHoc nh ON nh.MaNganh = lhc.MaNganh
      LEFT JOIN dbo.NguoiDung cv ON cv.MaNguoiDung = lhc.MaCoVanHocTap
      WHERE 1 = 1
    `;
    if (maNganh && maNganh.trim() !== '') {
      classesReq.input('MaNganh', sql.VarChar(20), maNganh.trim());
      classesSql += ` AND lhc.MaNganh = @MaNganh`;
    }
    if (maLopHanhChinh && maLopHanhChinh.trim() !== '') {
      classesReq.input(
        'MaLopHanhChinh',
        sql.VarChar(30),
        maLopHanhChinh.trim()
      );
      classesSql += ` AND lhc.MaLopHanhChinh = @MaLopHanhChinh`;
    }
    classesSql += ` ORDER BY lhc.MaLopHanhChinh ASC`;
    const classesRes = await classesReq.query(classesSql);

    const advisorsRes = await pool.request().query(`
      SELECT MaNguoiDung, TenDangNhap, HoTen, VaiTro
      FROM dbo.NguoiDung
      WHERE VaiTro IN ('CoVanHocTap', 'GiangVien')
        AND TrangThaiHoatDong = 1
      ORDER BY CASE WHEN VaiTro = 'CoVanHocTap' THEN 0 ELSE 1 END, HoTen ASC
    `);

    const lecturersRes = await pool.request().query(`
      SELECT MaNguoiDung, TenDangNhap, HoTen, VaiTro
      FROM dbo.NguoiDung
      WHERE VaiTro IN ('GiangVien', 'CoVanHocTap')
        AND TrangThaiHoatDong = 1
      ORDER BY HoTen ASC
    `);

    const subjectsRes = await pool.request().query(`
      SELECT
        mh.MaMonHoc,
        mh.TenMonHoc,
        mh.MaKhoa,
        mh.SoTinChi,
        mh.TyLeGiuaKy,
        mh.TyLeCuoiKy,
        ISNULL((
          SELECT STRING_AGG(ctk.MaNganh, ',')
          FROM dbo.ChuongTrinhKhung ctk
          WHERE ctk.MaMonHoc = mh.MaMonHoc
        ), '') AS MaNganhList
      FROM dbo.MonHoc mh
      ORDER BY mh.MaMonHoc ASC
    `);

    const lhpReq = pool.request();
    let lhpSql = `
      SELECT
        lhp.MaLopHocPhan,
        lhp.TenNhom,
        (mh.TenMonHoc + N' - ' + lhp.TenNhom) AS TenLopHocPhan,
        lhp.MaHocKy,
        lhp.MaMonHoc,
        mh.TenMonHoc,
        mh.SoTinChi,
        lhp.MaLopHanhChinh,
        lhc.TenLopHanhChinh,
        lhc.MaNganh,
        lhp.MaGiangVien,
        gv.HoTen AS TenGiangVien,
        lhp.PhongHoc,
        lhp.ThuTrongTuan,
        lhp.TietBatDau,
        lhp.SoTiet,
        lhp.LichHoc
      FROM dbo.LopHocPhan lhp
      INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
      LEFT JOIN dbo.LopHanhChinh lhc ON lhc.MaLopHanhChinh = lhp.MaLopHanhChinh
      LEFT JOIN dbo.NguoiDung gv ON gv.MaNguoiDung = lhp.MaGiangVien
      WHERE 1 = 1
    `;
    if (targetSemester) {
      lhpReq.input('LhpHocKy', sql.VarChar(20), targetSemester);
      lhpSql += ` AND lhp.MaHocKy = @LhpHocKy`;
    }
    if (maNganh && maNganh.trim() !== '') {
      lhpReq.input('LhpNganh', sql.VarChar(20), maNganh.trim());
      lhpSql += `
        AND (
          lhc.MaNganh = @LhpNganh
          OR EXISTS (
            SELECT 1 FROM dbo.ChuongTrinhKhung ctk
            WHERE ctk.MaMonHoc = lhp.MaMonHoc AND ctk.MaNganh = @LhpNganh
          )
        )
      `;
    }
    if (maLopHanhChinh && maLopHanhChinh.trim() !== '') {
      lhpReq.input('LhpLopHC', sql.VarChar(30), maLopHanhChinh.trim());
      lhpSql += ` AND lhp.MaLopHanhChinh = @LhpLopHC`;
    }
    if (search && search.trim() !== '') {
      lhpReq.input('Search', sql.NVarChar(150), `%${search.trim()}%`);
      lhpSql += `
        AND (
          lhp.MaLopHocPhan LIKE @Search
          OR lhp.TenNhom LIKE @Search
          OR mh.TenMonHoc LIKE @Search
          OR lhp.MaMonHoc LIKE @Search
          OR ISNULL(lhp.MaLopHanhChinh, '') LIKE @Search
          OR ISNULL(gv.HoTen, '') LIKE @Search
        )
      `;
    }
    lhpSql += ` ORDER BY lhp.MaLopHocPhan ASC`;
    const lhpRes = await lhpReq.query(lhpSql);

    const tkbReq = pool.request();
    let tkbSql = `
      SELECT
        tkb.MaLich,
        tkb.MaLopHocPhan,
        lhp.MaHocKy,
        (mh.TenMonHoc + N' - ' + lhp.TenNhom) AS TenLopHocPhan,
        lhp.MaMonHoc,
        mh.TenMonHoc,
        lhp.MaLopHanhChinh,
        lhc.TenLopHanhChinh,
        lhc.MaNganh,
        lhp.MaGiangVien,
        gv.HoTen AS TenGiangVien,
        tkb.ThuTrongTuan,
        tkb.TietBatDau,
        tkb.SoTiet,
        COALESCE(tkb.PhongHoc, lhp.PhongHoc, N'') AS PhongHoc,
        tkb.GhiChu,
        ts.TyLeGiuaKy AS TrongSoGiuaKy,
        ts.TyLeCuoiKy AS TrongSoCuoiKy
      FROM dbo.ThoiKhoaBieuLHP tkb
      INNER JOIN dbo.LopHocPhan lhp ON lhp.MaLopHocPhan = tkb.MaLopHocPhan
      INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
      LEFT JOIN dbo.LopHanhChinh lhc ON lhc.MaLopHanhChinh = lhp.MaLopHanhChinh
      LEFT JOIN dbo.NguoiDung gv ON gv.MaNguoiDung = lhp.MaGiangVien
      LEFT JOIN dbo.CauHinhTrongSoMonHoc ts
        ON ts.MaHocKy = lhp.MaHocKy AND ts.MaMonHoc = lhp.MaMonHoc
      WHERE 1 = 1
    `;
    if (targetSemester) {
      tkbReq.input('TkbHocKy', sql.VarChar(20), targetSemester);
      tkbSql += ` AND lhp.MaHocKy = @TkbHocKy`;
    }
    if (maNganh && maNganh.trim() !== '') {
      tkbReq.input('TkbNganh', sql.VarChar(20), maNganh.trim());
      tkbSql += `
        AND (
          lhc.MaNganh = @TkbNganh
          OR EXISTS (
            SELECT 1 FROM dbo.ChuongTrinhKhung ctk
            WHERE ctk.MaMonHoc = lhp.MaMonHoc AND ctk.MaNganh = @TkbNganh
          )
        )
      `;
    }
    if (maLopHanhChinh && maLopHanhChinh.trim() !== '') {
      tkbReq.input('TkbLopHC', sql.VarChar(30), maLopHanhChinh.trim());
      tkbSql += ` AND lhp.MaLopHanhChinh = @TkbLopHC`;
    }
    if (search && search.trim() !== '') {
      tkbReq.input('TkbSearch', sql.NVarChar(150), `%${search.trim()}%`);
      tkbSql += `
        AND (
          tkb.MaLopHocPhan LIKE @TkbSearch
          OR mh.TenMonHoc LIKE @TkbSearch
          OR lhp.MaMonHoc LIKE @TkbSearch
          OR ISNULL(gv.HoTen, '') LIKE @TkbSearch
          OR ISNULL(tkb.PhongHoc, '') LIKE @TkbSearch
        )
      `;
    }
    tkbSql += ` ORDER BY tkb.ThuTrongTuan ASC, tkb.TietBatDau ASC, tkb.MaLopHocPhan ASC`;
    const tkbRes = await tkbReq.query(tkbSql);

    return {
      selectedHocKy: targetSemester,
      isSemesterLocked,
      majors: majorsRes.recordset,
      semesters: semestersRes.recordset,
      weights: weightsRes.recordset,
      administrativeClasses: classesRes.recordset,
      advisors: advisorsRes.recordset,
      lecturers: lecturersRes.recordset,
      subjects: subjectsRes.recordset,
      courseSections: lhpRes.recordset,
      schedules: tkbRes.recordset,
    };
  }

  async saveSemester(payload) {
    await this.ensureSchema();
    const pool = await getDbPool();
    const transaction = new sql.Transaction(pool);
    await transaction.begin();

    try {
      const trangThaiHocKy = payload.trangThaiHocKy
        ? String(payload.trangThaiHocKy)
        : payload.laHocKyHienHanh
          ? 'DangDienRa'
          : payload.trangThaiHoatDong === false
            ? 'DaKetThuc'
            : 'SapDienRa';

      if (trangThaiHocKy === 'DangDienRa') {
        await new sql.Request(transaction).query(`
          UPDATE dbo.HocKy
          SET TrangThaiHocKy = N'SapDienRa'
          WHERE TrangThaiHocKy = N'DangDienRa'
        `);
      }

      const exists = await new sql.Request(transaction)
        .input('MaHocKy', sql.VarChar(20), payload.maHocKy)
        .query(`SELECT 1 AS Ok FROM dbo.HocKy WHERE MaHocKy = @MaHocKy`);

      const req = new sql.Request(transaction)
        .input('MaHocKy', sql.VarChar(20), payload.maHocKy)
        .input('TenHocKy', sql.NVarChar(100), payload.tenHocKy)
        .input('NamHoc', sql.VarChar(20), payload.namHoc)
        .input('NgayBatDau', sql.VarChar(20), payload.ngayBatDau || null)
        .input('NgayKetThuc', sql.VarChar(20), payload.ngayKetThuc || null)
        .input('TrangThaiHocKy', sql.NVarChar(30), trangThaiHocKy);

      if (exists.recordset.length > 0) {
        await req.query(`
          UPDATE dbo.HocKy
          SET
            TenHocKy = @TenHocKy,
            NamHoc = @NamHoc,
            NgayBatDau = TRY_CAST(@NgayBatDau AS DATE),
            NgayKetThuc = TRY_CAST(@NgayKetThuc AS DATE),
            TrangThaiHocKy = @TrangThaiHocKy
          WHERE MaHocKy = @MaHocKy
        `);
      } else {
        await req.query(`
          INSERT INTO dbo.HocKy (
            MaHocKy, TenHocKy, NamHoc, NgayBatDau, NgayKetThuc, TrangThaiHocKy
          )
          VALUES (
            @MaHocKy, @TenHocKy, @NamHoc,
            TRY_CAST(@NgayBatDau AS DATE), TRY_CAST(@NgayKetThuc AS DATE),
            @TrangThaiHocKy
          )
        `);
      }

      await transaction.commit();
    } catch (err) {
      await transaction.rollback();
      throw err;
    }
  }

  async setActiveSemester(maHocKy) {
    await this.ensureSchema();
    const pool = await getDbPool();
    const transaction = new sql.Transaction(pool);
    await transaction.begin();

    try {
      await new sql.Request(transaction).query(`
        UPDATE dbo.HocKy
        SET TrangThaiHocKy = N'SapDienRa'
        WHERE TrangThaiHocKy = N'DangDienRa'
      `);

      const res = await new sql.Request(transaction)
        .input('MaHocKy', sql.VarChar(20), maHocKy)
        .query(`
          UPDATE dbo.HocKy
          SET TrangThaiHocKy = N'DangDienRa'
          WHERE MaHocKy = @MaHocKy
        `);

      if (res.rowsAffected[0] === 0) {
        await transaction.rollback();
        return false;
      }

      await transaction.commit();
      return true;
    } catch (err) {
      await transaction.rollback();
      throw err;
    }
  }

  async saveWeightConfig(payload) {
    await this.ensureSchema();
    const pool = await getDbPool();

    const hkCheck = await pool
      .request()
      .input('MaHocKy', sql.VarChar(20), payload.maHocKy)
      .query(`SELECT TrangThaiHocKy FROM dbo.HocKy WHERE MaHocKy = @MaHocKy`);

    if (hkCheck.recordset.length === 0) {
      return { ok: false, status: 404, message: 'Không tìm thấy học kỳ.' };
    }
    if (hkCheck.recordset[0].TrangThaiHocKy === 'DaKetThuc') {
      return {
        ok: false,
        status: 403,
        message: 'Học kỳ đã kết thúc, không thể thay đổi trọng số điểm.',
      };
    }

    const tyLeGiuaKy = Math.round(Number(payload.trongSoGiuaKy || 0));
    const tyLeCuoiKy = Math.round(Number(payload.trongSoCuoiKy || 0));
    if (tyLeGiuaKy + tyLeCuoiKy !== 100) {
      return {
        ok: false,
        status: 400,
        message: `Tổng tỷ lệ giữa kỳ và cuối kỳ phải bằng 100% (hiện tại là ${tyLeGiuaKy + tyLeCuoiKy}%).`,
      };
    }

    const monCode = (payload.maMonHoc || '').trim();
    const monExists = await pool
      .request()
      .input('MaMonHoc', sql.VarChar(20), monCode)
      .query(`SELECT 1 AS Ok FROM dbo.MonHoc WHERE MaMonHoc = @MaMonHoc`);

    if (monExists.recordset.length === 0) {
      return {
        ok: false,
        status: 404,
        message: `Không tìm thấy môn học "${monCode}" trong bảng MonHoc.`,
      };
    }

    const existing = await pool
      .request()
      .input('MaHocKy', sql.VarChar(20), payload.maHocKy)
      .input('MaMonHoc', sql.VarChar(20), monCode)
      .query(`
        SELECT TOP 1 MaCauHinh
        FROM dbo.CauHinhTrongSoMonHoc
        WHERE MaHocKy = @MaHocKy AND MaMonHoc = @MaMonHoc
      `);

    const saveReq = pool
      .request()
      .input('MaHocKy', sql.VarChar(20), payload.maHocKy)
      .input('MaMonHoc', sql.VarChar(20), monCode)
      .input('TyLeGiuaKy', sql.Int, tyLeGiuaKy)
      .input('TyLeCuoiKy', sql.Int, tyLeCuoiKy)
      .input('GhiChu', sql.NVarChar(255), payload.ghiChu || null)
      .input('NguoiThietLap', sql.VarChar(30), payload.nguoiThietLap || 'ND_PDT01');

    if (existing.recordset.length > 0) {
      saveReq.input('MaCauHinh', sql.Int, existing.recordset[0].MaCauHinh);
      await saveReq.query(`
        UPDATE dbo.CauHinhTrongSoMonHoc
        SET
          TyLeGiuaKy = @TyLeGiuaKy,
          TyLeCuoiKy = @TyLeCuoiKy,
          GhiChu = @GhiChu,
          NguoiThietLap = @NguoiThietLap,
          NgayThietLap = SYSDATETIME()
        WHERE MaCauHinh = @MaCauHinh
      `);
      return {
        ok: true,
        status: 200,
        message: `Đã cập nhật trọng số môn ${monCode} (${tyLeGiuaKy}% / ${tyLeCuoiKy}%) cho học kỳ ${payload.maHocKy}.`,
      };
    }

    await saveReq.query(`
      INSERT INTO dbo.CauHinhTrongSoMonHoc (
        MaMonHoc, MaHocKy, TyLeGiuaKy, TyLeCuoiKy, GhiChu, NguoiThietLap
      )
      VALUES (
        @MaMonHoc, @MaHocKy, @TyLeGiuaKy, @TyLeCuoiKy, @GhiChu, @NguoiThietLap
      )
    `);

    return {
      ok: true,
      status: 201,
      message: `Đã lưu trọng số môn ${monCode} (${tyLeGiuaKy}% / ${tyLeCuoiKy}%) cho học kỳ ${payload.maHocKy}.`,
    };
  }

  async deleteWeightConfig(maTrongSo) {
    await this.ensureSchema();
    const pool = await getDbPool();
    const id = Number(maTrongSo);

    const check = await pool
      .request()
      .input('MaCauHinh', sql.Int, id)
      .query(`
        SELECT hk.TrangThaiHocKy
        FROM dbo.CauHinhTrongSoMonHoc ch
        LEFT JOIN dbo.HocKy hk ON hk.MaHocKy = ch.MaHocKy
        WHERE ch.MaCauHinh = @MaCauHinh
      `);

    if (check.recordset.length === 0) {
      return { ok: false, status: 404, message: 'Không tìm thấy cấu hình trọng số.' };
    }
    if (check.recordset[0].TrangThaiHocKy === 'DaKetThuc') {
      return {
        ok: false,
        status: 403,
        message: 'Học kỳ đã kết thúc, không thể xóa cấu hình trọng số.',
      };
    }

    await pool
      .request()
      .input('MaCauHinh', sql.Int, id)
      .query(`DELETE FROM dbo.CauHinhTrongSoMonHoc WHERE MaCauHinh = @MaCauHinh`);

    return { ok: true, status: 200, message: 'Đã xóa cấu hình trọng số.' };
  }

  async assignClassAdvisor(maLopHanhChinh, maCoVanHocTap, maHocKy = '') {
    await this.ensureSchema();
    const pool = await getDbPool();

    if (maHocKy && maHocKy.trim() !== '') {
      const hkRes = await pool
        .request()
        .input('MaHocKy', sql.VarChar(20), maHocKy.trim())
        .query(`SELECT TrangThaiHocKy FROM dbo.HocKy WHERE MaHocKy = @MaHocKy`);
      if (hkRes.recordset[0]?.TrangThaiHocKy === 'DaKetThuc') {
        return {
          ok: false,
          status: 403,
          message: 'Học kỳ đã kết thúc, không thể thay đổi phân công.',
        };
      }
    }

    const res = await pool
      .request()
      .input('MaLopHanhChinh', sql.VarChar(30), maLopHanhChinh)
      .input(
        'MaCoVanHocTap',
        sql.VarChar(30),
        maCoVanHocTap && maCoVanHocTap.trim() !== ''
          ? maCoVanHocTap.trim()
          : null
      )
      .query(`
        UPDATE dbo.LopHanhChinh
        SET MaCoVanHocTap = @MaCoVanHocTap
        WHERE MaLopHanhChinh = @MaLopHanhChinh
      `);

    if (res.rowsAffected[0] === 0) {
      return { ok: false, status: 404, message: 'Không tìm thấy lớp hành chính.' };
    }

    return {
      ok: true,
      status: 200,
      message: 'Đã phân công cố vấn học tập cho lớp hành chính.',
    };
  }

  async assignCourseSectionLecturer(maLopHocPhan, maGiangVien, phongHoc = '') {
    await this.ensureSchema();
    const pool = await getDbPool();

    const lhpRes = await pool
      .request()
      .input('MaLopHocPhan', sql.VarChar(30), maLopHocPhan)
      .query(`
        SELECT lhp.MaLopHocPhan, lhp.MaHocKy, hk.TrangThaiHocKy
        FROM dbo.LopHocPhan lhp
        LEFT JOIN dbo.HocKy hk ON hk.MaHocKy = lhp.MaHocKy
        WHERE lhp.MaLopHocPhan = @MaLopHocPhan
      `);

    if (lhpRes.recordset.length === 0) {
      return { ok: false, status: 404, message: 'Không tìm thấy lớp học phần.' };
    }
    if (lhpRes.recordset[0].TrangThaiHocKy === 'DaKetThuc') {
      return {
        ok: false,
        status: 403,
        message: 'Học kỳ đã kết thúc, không thể thay đổi phân công giảng viên.',
      };
    }

    const gvVal =
      maGiangVien && maGiangVien.trim() !== '' ? maGiangVien.trim() : null;
    const phongVal =
      phongHoc && phongHoc.trim() !== '' ? phongHoc.trim() : null;

    await pool
      .request()
      .input('MaLopHocPhan', sql.VarChar(30), maLopHocPhan)
      .input('MaGiangVien', sql.VarChar(30), gvVal)
      .input('PhongHoc', sql.NVarChar(50), phongVal)
      .query(`
        UPDATE dbo.LopHocPhan
        SET
          MaGiangVien = @MaGiangVien,
          PhongHoc = COALESCE(@PhongHoc, PhongHoc)
        WHERE MaLopHocPhan = @MaLopHocPhan
      `);

    return {
      ok: true,
      status: 200,
      message: `Đã phân công giảng viên cho lớp học phần ${maLopHocPhan}.`,
    };
  }

  async saveScheduleSlot(payload) {
    await this.ensureSchema();
    const pool = await getDbPool();

    const maLich = Number(payload.maLich || payload.MaLich || 0);
    const thu = Number(payload.thuTrongTuan);
    const tietBatDau = Number(payload.tietBatDau);
    const soTiet = Number(payload.soTiet || 2);
    const tietKetThuc = tietBatDau + soTiet - 1;
    const thuText = formatThuLabel(thu);

    const lhpRes = await pool
      .request()
      .input('MaLopHocPhan', sql.VarChar(30), payload.maLopHocPhan)
      .query(`
        SELECT
          lhp.MaLopHocPhan,
          lhp.MaHocKy,
          lhp.MaLopHanhChinh,
          lhp.MaGiangVien,
          gv.HoTen AS TenGiangVien,
          lhp.PhongHoc,
          hk.TrangThaiHocKy
        FROM dbo.LopHocPhan lhp
        LEFT JOIN dbo.NguoiDung gv ON gv.MaNguoiDung = lhp.MaGiangVien
        LEFT JOIN dbo.HocKy hk ON hk.MaHocKy = lhp.MaHocKy
        WHERE lhp.MaLopHocPhan = @MaLopHocPhan
      `);

    const lhp = lhpRes.recordset[0];
    if (!lhp) {
      return {
        ok: false,
        status: 404,
        message: 'Không tìm thấy lớp học phần.',
      };
    }

    if (lhp.TrangThaiHocKy === 'DaKetThuc') {
      return {
        ok: false,
        status: 403,
        message: 'Học kỳ đã kết thúc, không thể sắp hoặc chỉnh sửa thời khóa biểu.',
      };
    }

    const phongSuDung =
      payload.phongHoc && payload.phongHoc.trim() !== ''
        ? payload.phongHoc.trim()
        : lhp.PhongHoc || '';

    const conflictRes = await pool
      .request()
      .input('MaHocKy', sql.VarChar(20), lhp.MaHocKy)
      .input('ThuTrongTuan', sql.Int, thu)
      .input('TietBatDau', sql.Int, tietBatDau)
      .input('TietKetThuc', sql.Int, tietKetThuc)
      .input('MaGiangVien', sql.VarChar(30), lhp.MaGiangVien || '')
      .input('MaLopHanhChinh', sql.VarChar(30), lhp.MaLopHanhChinh || '')
      .input('PhongHoc', sql.NVarChar(50), phongSuDung)
      .input('MaLich', sql.Int, maLich)
      .query(`
        SELECT TOP 1
          tkb.MaLopHocPhan,
          lhp2.MaGiangVien,
          gv2.HoTen AS TenGiangVien,
          lhp2.MaLopHanhChinh,
          COALESCE(tkb.PhongHoc, lhp2.PhongHoc, N'') AS PhongHoc
        FROM dbo.ThoiKhoaBieuLHP tkb
        INNER JOIN dbo.LopHocPhan lhp2 ON lhp2.MaLopHocPhan = tkb.MaLopHocPhan
        LEFT JOIN dbo.NguoiDung gv2 ON gv2.MaNguoiDung = lhp2.MaGiangVien
        WHERE lhp2.MaHocKy = @MaHocKy
          AND tkb.ThuTrongTuan = @ThuTrongTuan
          AND tkb.TietBatDau <= @TietKetThuc
          AND (tkb.TietBatDau + tkb.SoTiet - 1) >= @TietBatDau
          AND (@MaLich = 0 OR tkb.MaLich <> @MaLich)
          AND (
            (@MaGiangVien <> '' AND lhp2.MaGiangVien = @MaGiangVien)
            OR (@MaLopHanhChinh <> '' AND lhp2.MaLopHanhChinh = @MaLopHanhChinh)
            OR (@PhongHoc <> '' AND COALESCE(tkb.PhongHoc, lhp2.PhongHoc, N'') = @PhongHoc)
          )
      `);

    if (conflictRes.recordset.length > 0) {
      const c = conflictRes.recordset[0];
      const reasons = [];
      if (lhp.MaGiangVien && c.MaGiangVien === lhp.MaGiangVien) {
        reasons.push(`trùng lịch giảng viên (${c.TenGiangVien || c.MaGiangVien})`);
      }
      if (lhp.MaLopHanhChinh && c.MaLopHanhChinh === lhp.MaLopHanhChinh) {
        reasons.push(`trùng lịch lớp ${c.MaLopHanhChinh}`);
      }
      if (phongSuDung && c.PhongHoc === phongSuDung) {
        reasons.push(`trùng phòng ${phongSuDung}`);
      }
      const detail = reasons.length > 0 ? ` (${reasons.join(', ')})` : '';
      return {
        ok: false,
        status: 409,
        message: `Trùng lịch với lớp học phần ${c.MaLopHocPhan} cùng ${thuText} tiết ${tietBatDau}–${tietKetThuc}${detail}.`,
      };
    }

    const ghiChuVal =
      payload.ghiChu && payload.ghiChu.trim() !== ''
        ? payload.ghiChu.trim()
        : null;

    if (maLich > 0) {
      const updRes = await pool
        .request()
        .input('MaLich', sql.Int, maLich)
        .input('MaLopHocPhan', sql.VarChar(30), payload.maLopHocPhan)
        .input('ThuTrongTuan', sql.Int, thu)
        .input('TietBatDau', sql.Int, tietBatDau)
        .input('SoTiet', sql.Int, soTiet)
        .input('PhongHoc', sql.NVarChar(50), phongSuDung || null)
        .input('GhiChu', sql.NVarChar(255), ghiChuVal)
        .query(`
          UPDATE dbo.ThoiKhoaBieuLHP
          SET
            MaLopHocPhan = @MaLopHocPhan,
            ThuTrongTuan = @ThuTrongTuan,
            TietBatDau = @TietBatDau,
            SoTiet = @SoTiet,
            PhongHoc = @PhongHoc,
            GhiChu = @GhiChu
          WHERE MaLich = @MaLich
        `);

      if (updRes.rowsAffected[0] === 0) {
        return {
          ok: false,
          status: 404,
          message: 'Không tìm thấy tiết lịch cần cập nhật.',
        };
      }
    } else {
      await pool
        .request()
        .input('MaLopHocPhan', sql.VarChar(30), payload.maLopHocPhan)
        .input('ThuTrongTuan', sql.Int, thu)
        .input('TietBatDau', sql.Int, tietBatDau)
        .input('SoTiet', sql.Int, soTiet)
        .input('PhongHoc', sql.NVarChar(50), phongSuDung || null)
        .input('GhiChu', sql.NVarChar(255), ghiChuVal)
        .query(`
          INSERT INTO dbo.ThoiKhoaBieuLHP (
            MaLopHocPhan, ThuTrongTuan, TietBatDau, SoTiet, PhongHoc, GhiChu
          )
          VALUES (
            @MaLopHocPhan, @ThuTrongTuan, @TietBatDau, @SoTiet, @PhongHoc, @GhiChu
          )
        `);
    }

    const lichText = `${thuText} (Tiết ${tietBatDau}-${tietKetThuc})`;
    await pool
      .request()
      .input('MaLopHocPhan', sql.VarChar(30), payload.maLopHocPhan)
      .input('ThuTrongTuan', sql.NVarChar(20), thuText)
      .input('TietBatDau', sql.Int, tietBatDau)
      .input('SoTiet', sql.Int, soTiet)
      .input('PhongHoc', sql.NVarChar(50), phongSuDung || null)
      .input('LichHoc', sql.NVarChar(150), lichText)
      .query(`
        UPDATE dbo.LopHocPhan
        SET
          ThuTrongTuan = @ThuTrongTuan,
          TietBatDau = @TietBatDau,
          SoTiet = @SoTiet,
          PhongHoc = COALESCE(@PhongHoc, PhongHoc),
          LichHoc = @LichHoc
        WHERE MaLopHocPhan = @MaLopHocPhan
      `);

    return {
      ok: true,
      status: 200,
      message:
        maLich > 0
          ? 'Đã cập nhật tiết thời khóa biểu thành công.'
          : 'Đã thêm tiết vào thời khóa biểu thành công.',
    };
  }

  async createScheduleSlot(payload) {
    return await this.saveScheduleSlot(payload);
  }

  async deleteScheduleSlot(maLich) {
    await this.ensureSchema();
    const pool = await getDbPool();
    const id = Number(maLich);

    const targetRes = await pool
      .request()
      .input('MaLich', sql.Int, id)
      .query(`
        SELECT tkb.MaLopHocPhan, hk.TrangThaiHocKy
        FROM dbo.ThoiKhoaBieuLHP tkb
        INNER JOIN dbo.LopHocPhan lhp ON lhp.MaLopHocPhan = tkb.MaLopHocPhan
        LEFT JOIN dbo.HocKy hk ON hk.MaHocKy = lhp.MaHocKy
        WHERE tkb.MaLich = @MaLich
      `);

    const target = targetRes.recordset[0];
    if (!target) {
      return { ok: false, status: 404, message: 'Không tìm thấy lịch học phần.' };
    }
    if (target.TrangThaiHocKy === 'DaKetThuc') {
      return {
        ok: false,
        status: 403,
        message: 'Học kỳ đã kết thúc, không thể xóa thời khóa biểu.',
      };
    }

    const maLopHocPhan = target.MaLopHocPhan;
    const res = await pool
      .request()
      .input('MaLich', sql.Int, id)
      .query(`DELETE FROM dbo.ThoiKhoaBieuLHP WHERE MaLich = @MaLich`);

    if (res.rowsAffected[0] > 0 && maLopHocPhan) {
      const nextSlotRes = await pool
        .request()
        .input('MaLopHocPhan', sql.VarChar(30), maLopHocPhan)
        .query(`
          SELECT TOP 1 ThuTrongTuan, TietBatDau, SoTiet, PhongHoc
          FROM dbo.ThoiKhoaBieuLHP
          WHERE MaLopHocPhan = @MaLopHocPhan
          ORDER BY ThuTrongTuan ASC, TietBatDau ASC
        `);

      const nextSlot = nextSlotRes.recordset[0];
      if (nextSlot) {
        const thuText = formatThuLabel(nextSlot.ThuTrongTuan);
        const tietEnd =
          Number(nextSlot.TietBatDau) + Number(nextSlot.SoTiet || 2) - 1;
        await pool
          .request()
          .input('MaLopHocPhan', sql.VarChar(30), maLopHocPhan)
          .input('ThuTrongTuan', sql.NVarChar(20), thuText)
          .input('TietBatDau', sql.Int, Number(nextSlot.TietBatDau))
          .input('SoTiet', sql.Int, Number(nextSlot.SoTiet || 2))
          .input('PhongHoc', sql.NVarChar(50), nextSlot.PhongHoc || null)
          .input(
            'LichHoc',
            sql.NVarChar(150),
            `${thuText} (Tiết ${nextSlot.TietBatDau}-${tietEnd})`
          )
          .query(`
            UPDATE dbo.LopHocPhan
            SET
              ThuTrongTuan = @ThuTrongTuan,
              TietBatDau = @TietBatDau,
              SoTiet = @SoTiet,
              PhongHoc = COALESCE(@PhongHoc, PhongHoc),
              LichHoc = @LichHoc
            WHERE MaLopHocPhan = @MaLopHocPhan
          `);
      } else {
        await pool
          .request()
          .input('MaLopHocPhan', sql.VarChar(30), maLopHocPhan)
          .query(`
            UPDATE dbo.LopHocPhan
            SET ThuTrongTuan = NULL, TietBatDau = NULL, SoTiet = NULL, LichHoc = NULL
            WHERE MaLopHocPhan = @MaLopHocPhan
          `);
      }
    }

    return {
      ok: true,
      status: 200,
      message: 'Đã xóa tiết khỏi thời khóa biểu.',
    };
  }
}

module.exports = new HocKyTrongSoRepository();