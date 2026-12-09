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

class DanhMucKhungRepository {
  async ensureSchema() {
    const pool = await getDbPool();
    await pool.request().query(`
      IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'Khoa' AND schema_id = SCHEMA_ID('dbo'))
      BEGIN
        CREATE TABLE dbo.Khoa (
          MaKhoa VARCHAR(20) NOT NULL PRIMARY KEY,
          TenKhoa NVARCHAR(150) NOT NULL
        );
      END;

      IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'NganhHoc' AND schema_id = SCHEMA_ID('dbo'))
      BEGIN
        CREATE TABLE dbo.NganhHoc (
          MaNganh VARCHAR(20) NOT NULL PRIMARY KEY,
          MaKhoa VARCHAR(20) NOT NULL,
          TenNganh NVARCHAR(150) NOT NULL,
          TongTinChiYeuCau INT NOT NULL DEFAULT 120
        );
      END;

      IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'MonHoc' AND schema_id = SCHEMA_ID('dbo'))
      BEGIN
        CREATE TABLE dbo.MonHoc (
          MaMonHoc VARCHAR(20) NOT NULL PRIMARY KEY,
          MaKhoa VARCHAR(20) NOT NULL,
          TenMonHoc NVARCHAR(150) NOT NULL,
          SoTinChi INT NOT NULL DEFAULT 3,
          SoTietLyThuyet INT NOT NULL DEFAULT 30,
          SoTietThucHanh INT NOT NULL DEFAULT 15,
          MaMonTienQuyet VARCHAR(20) NULL,
          TyLeGiuaKy INT NOT NULL DEFAULT 30,
          TyLeCuoiKy INT NOT NULL DEFAULT 70,
          NguoiCapNhat VARCHAR(30) NULL,
          NgayCapNhat DATETIME2 NOT NULL DEFAULT SYSDATETIME()
        );
      END;

      IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'ChuongTrinhKhung' AND schema_id = SCHEMA_ID('dbo'))
      BEGIN
        CREATE TABLE dbo.ChuongTrinhKhung (
          MaChuongTrinhKhung INT IDENTITY(1,1) PRIMARY KEY,
          MaNganh VARCHAR(20) NOT NULL,
          MaMonHoc VARCHAR(20) NOT NULL,
          HocKyDuKien INT NOT NULL DEFAULT 1,
          BatBuoc BIT NOT NULL DEFAULT 1
        );
      END;
    `);
  }

  async getOverview({ maNganh = '', maKhoa = '', search = '' } = {}) {
    await this.ensureSchema();
    const pool = await getDbPool();

    const departmentsRes = await pool.request().query(`
      SELECT
        k.MaKhoa,
        k.TenKhoa,
        (SELECT COUNT(*) FROM dbo.NganhHoc nh WHERE nh.MaKhoa = k.MaKhoa) AS SoNganh,
        (SELECT COUNT(*) FROM dbo.MonHoc mh WHERE mh.MaKhoa = k.MaKhoa) AS SoMonHoc
      FROM dbo.Khoa k
      ORDER BY k.MaKhoa ASC
    `);

    const majorsReq = pool.request();
    let majorsSql = `
      SELECT
        nh.MaNganh,
        nh.MaKhoa,
        k.TenKhoa,
        nh.TenNganh,
        nh.TongTinChiYeuCau,
        ISNULL((
          SELECT SUM(mh.SoTinChi)
          FROM dbo.ChuongTrinhKhung ctk
          INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = ctk.MaMonHoc
          WHERE ctk.MaNganh = nh.MaNganh
        ), 0) AS TongTinChiDaXep,
        (
          SELECT COUNT(*)
          FROM dbo.ChuongTrinhKhung ctk
          WHERE ctk.MaNganh = nh.MaNganh
        ) AS SoHocPhanDaXep
      FROM dbo.NganhHoc nh
      LEFT JOIN dbo.Khoa k ON k.MaKhoa = nh.MaKhoa
      WHERE 1 = 1
    `;
    if (maKhoa && maKhoa.trim() !== '') {
      majorsReq.input('FilterMaKhoa', sql.VarChar(20), maKhoa.trim());
      majorsSql += ` AND nh.MaKhoa = @FilterMaKhoa`;
    }
    majorsSql += ` ORDER BY nh.MaNganh ASC`;
    const majorsRes = await majorsReq.query(majorsSql);

    const hasRequestedMajor =
      maNganh &&
      maNganh.trim() !== '' &&
      majorsRes.recordset.some(
        (m) => String(m.MaNganh).toLowerCase() === maNganh.trim().toLowerCase()
      );

    const selectedMajor = hasRequestedMajor
      ? maNganh.trim()
      : majorsRes.recordset[0]?.MaNganh || '';

    const subjectsReq = pool.request();
    let subjectsSql = `
      SELECT
        mh.MaMonHoc,
        mh.MaKhoa,
        k.TenKhoa,
        mh.TenMonHoc,
        mh.SoTinChi,
        mh.SoTietLyThuyet,
        mh.SoTietThucHanh,
        mh.MaMonTienQuyet,
        mh.TyLeGiuaKy,
        mh.TyLeCuoiKy
      FROM dbo.MonHoc mh
      LEFT JOIN dbo.Khoa k ON k.MaKhoa = mh.MaKhoa
      WHERE 1 = 1
    `;
    if (maKhoa && maKhoa.trim() !== '') {
      subjectsReq.input('MaKhoa', sql.VarChar(20), maKhoa.trim());
      subjectsSql += ` AND mh.MaKhoa = @MaKhoa`;
    }
    if (search && search.trim() !== '') {
      subjectsReq.input('Search', sql.NVarChar(150), `%${search.trim()}%`);
      subjectsSql += `
        AND (
          mh.MaMonHoc LIKE @Search
          OR mh.TenMonHoc LIKE @Search
          OR ISNULL(k.TenKhoa, N'') LIKE @Search
        )
      `;
    }
    subjectsSql += ` ORDER BY mh.MaMonHoc ASC`;
    const subjectsRes = await subjectsReq.query(subjectsSql);

    const curriculumReq = pool.request();
    let curriculumSql = `
      SELECT
        ctk.MaChuongTrinhKhung,
        ctk.MaNganh,
        nh.TenNganh,
        ctk.MaMonHoc,
        mh.TenMonHoc,
        mh.SoTinChi,
        mh.SoTietLyThuyet,
        mh.SoTietThucHanh,
        mh.MaKhoa,
        k.TenKhoa,
        ctk.HocKyDuKien,
        ctk.BatBuoc
      FROM dbo.ChuongTrinhKhung ctk
      INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = ctk.MaMonHoc
      LEFT JOIN dbo.NganhHoc nh ON nh.MaNganh = ctk.MaNganh
      LEFT JOIN dbo.Khoa k ON k.MaKhoa = mh.MaKhoa
      WHERE 1 = 1
    `;
    if (selectedMajor) {
      curriculumReq.input('MaNganh', sql.VarChar(20), selectedMajor);
      curriculumSql += ` AND ctk.MaNganh = @MaNganh`;
    } else {
      curriculumSql += ` AND 1 = 0`;
    }
    if (search && search.trim() !== '') {
      curriculumReq.input('CtkSearch', sql.NVarChar(150), `%${search.trim()}%`);
      curriculumSql += `
        AND (
          ctk.MaMonHoc LIKE @CtkSearch
          OR mh.TenMonHoc LIKE @CtkSearch
        )
      `;
    }
    curriculumSql += ` ORDER BY ctk.HocKyDuKien ASC, ctk.BatBuoc DESC, ctk.MaMonHoc ASC`;
    const curriculumRes = await curriculumReq.query(curriculumSql);

    return {
      selectedNganh: selectedMajor,
      departments: departmentsRes.recordset,
      majors: majorsRes.recordset,
      subjects: subjectsRes.recordset,
      curriculum: curriculumRes.recordset,
    };
  }

  async saveDepartment(payload) {
    await this.ensureSchema();
    const pool = await getDbPool();

    const maKhoa = String(payload.maKhoa || '').trim();
    const tenKhoa = String(payload.tenKhoa || '').trim();
    if (!maKhoa || !tenKhoa) {
      return {
        ok: false,
        status: 400,
        message: 'Vui lòng nhập đầy đủ Mã khoa và Tên khoa.',
      };
    }

    const exists = await pool
      .request()
      .input('MaKhoa', sql.VarChar(20), maKhoa)
      .query(`SELECT 1 AS Ok FROM dbo.Khoa WHERE MaKhoa = @MaKhoa`);

    const req = pool
      .request()
      .input('MaKhoa', sql.VarChar(20), maKhoa)
      .input('TenKhoa', sql.NVarChar(150), tenKhoa);

    if (exists.recordset.length > 0) {
      await req.query(`
        UPDATE dbo.Khoa
        SET TenKhoa = @TenKhoa
        WHERE MaKhoa = @MaKhoa
      `);
    } else {
      await req.query(`
        INSERT INTO dbo.Khoa (MaKhoa, TenKhoa)
        VALUES (@MaKhoa, @TenKhoa)
      `);
    }

    return { ok: true, status: 200, message: 'Đã lưu thông tin khoa.' };
  }

  async deleteDepartment(maKhoa) {
    await this.ensureSchema();
    const pool = await getDbPool();
    const code = String(maKhoa || '').trim();

    const used = await pool
      .request()
      .input('MaKhoa', sql.VarChar(20), code)
      .query(`
        SELECT
          (SELECT COUNT(*) FROM dbo.NganhHoc WHERE MaKhoa = @MaKhoa) AS CntNganh,
          (SELECT COUNT(*) FROM dbo.MonHoc WHERE MaKhoa = @MaKhoa) AS CntMon
      `);

    const row = used.recordset[0] || { CntNganh: 0, CntMon: 0 };
    if (row.CntNganh > 0 || row.CntMon > 0) {
      return {
        ok: false,
        status: 409,
        message: 'Không thể xóa khoa đang có ngành học hoặc môn học trực thuộc.',
      };
    }

    const res = await pool
      .request()
      .input('MaKhoa', sql.VarChar(20), code)
      .query(`DELETE FROM dbo.Khoa WHERE MaKhoa = @MaKhoa`);

    if (res.rowsAffected[0] === 0) {
      return { ok: false, status: 404, message: 'Không tìm thấy khoa.' };
    }

    return { ok: true, status: 200, message: 'Đã xóa khoa.' };
  }

  async saveMajor(payload) {
    await this.ensureSchema();
    const pool = await getDbPool();

    const maNganh = String(payload.maNganh || '').trim();
    const maKhoa = String(payload.maKhoa || '').trim();
    const tenNganh = String(payload.tenNganh || '').trim();
    const tongTinChi = Number(payload.tongTinChiYeuCau);

    if (!maNganh || !maKhoa || !tenNganh) {
      return {
        ok: false,
        status: 400,
        message: 'Vui lòng nhập đầy đủ Mã ngành, Tên ngành và Khoa.',
      };
    }
    if (!Number.isFinite(tongTinChi) || tongTinChi <= 0) {
      return {
        ok: false,
        status: 400,
        message: 'Tổng tín chỉ yêu cầu phải lớn hơn 0.',
      };
    }

    const khoaExists = await pool
      .request()
      .input('MaKhoa', sql.VarChar(20), maKhoa)
      .query(`SELECT 1 AS Ok FROM dbo.Khoa WHERE MaKhoa = @MaKhoa`);
    if (khoaExists.recordset.length === 0) {
      return {
        ok: false,
        status: 404,
        message: `Không tìm thấy khoa "${maKhoa}".`,
      };
    }

    const exists = await pool
      .request()
      .input('MaNganh', sql.VarChar(20), maNganh)
      .query(`SELECT 1 AS Ok FROM dbo.NganhHoc WHERE MaNganh = @MaNganh`);

    const req = pool
      .request()
      .input('MaNganh', sql.VarChar(20), maNganh)
      .input('MaKhoa', sql.VarChar(20), maKhoa)
      .input('TenNganh', sql.NVarChar(150), tenNganh)
      .input('TongTinChiYeuCau', sql.Int, Math.round(tongTinChi));

    if (exists.recordset.length > 0) {
      await req.query(`
        UPDATE dbo.NganhHoc
        SET
          MaKhoa = @MaKhoa,
          TenNganh = @TenNganh,
          TongTinChiYeuCau = @TongTinChiYeuCau
        WHERE MaNganh = @MaNganh
      `);
      return { ok: true, status: 200, message: 'Đã cập nhật ngành học.' };
    }

    await req.query(`
      INSERT INTO dbo.NganhHoc (MaNganh, MaKhoa, TenNganh, TongTinChiYeuCau)
      VALUES (@MaNganh, @MaKhoa, @TenNganh, @TongTinChiYeuCau)
    `);

    return { ok: true, status: 201, message: 'Đã thêm ngành học mới.' };
  }

  async deleteMajor(maNganh) {
    await this.ensureSchema();
    const pool = await getDbPool();
    const code = String(maNganh || '').trim();
    if (!code) {
      return { ok: false, status: 400, message: 'Thiếu mã ngành học.' };
    }

    const candidateTables = ['ChuongTrinhKhung', 'LopHanhChinh', 'NguoiDung', 'SinhVien'];

    for (const tbl of candidateTables) {
      const colRes = await pool
        .request()
        .input('TblName', sql.VarChar(128), `dbo.${tbl}`)
        .query(`
          SELECT CASE WHEN COL_LENGTH(@TblName, 'MaNganh') IS NULL THEN 0 ELSE 1 END AS HasCol
        `);

      if (Number(colRes.recordset[0]?.HasCol || 0) === 1) {
        const cntRes = await pool
          .request()
          .input('MaNganh', sql.VarChar(20), code)
          .query(`SELECT COUNT(*) AS Cnt FROM dbo.${tbl} WHERE MaNganh = @MaNganh`);

        if (Number(cntRes.recordset[0]?.Cnt || 0) > 0) {
          return {
            ok: false,
            status: 409,
            message: `Không thể xóa ngành đang có dữ liệu liên kết ở bảng ${tbl}.`,
          };
        }
      }
    }

    const res = await pool
      .request()
      .input('MaNganh', sql.VarChar(20), code)
      .query(`DELETE FROM dbo.NganhHoc WHERE MaNganh = @MaNganh`);

    if (res.rowsAffected[0] === 0) {
      return { ok: false, status: 404, message: 'Không tìm thấy ngành học.' };
    }

    return { ok: true, status: 200, message: 'Đã xóa ngành học.' };
  }
  async saveSubject(payload) {
    await this.ensureSchema();
    const pool = await getDbPool();

    const tyLeGiuaKy = Number(payload.tyLeGiuaKy ?? 30);
    const tyLeCuoiKy = Number(payload.tyLeCuoiKy ?? 70);
    if (tyLeGiuaKy + tyLeCuoiKy !== 100) {
      return {
        ok: false,
        status: 400,
        message: 'Tổng tỷ lệ điểm giữa kỳ và cuối kỳ phải bằng 100%.',
      };
    }

    const exists = await pool
      .request()
      .input('MaMonHoc', sql.VarChar(20), payload.maMonHoc)
      .query(`SELECT 1 AS Ok FROM dbo.MonHoc WHERE MaMonHoc = @MaMonHoc`);

    const req = pool
      .request()
      .input('MaMonHoc', sql.VarChar(20), payload.maMonHoc)
      .input('MaKhoa', sql.VarChar(20), payload.maKhoa || null)
      .input('TenMonHoc', sql.NVarChar(150), payload.tenMonHoc)
      .input('SoTinChi', sql.Int, Number(payload.soTinChi))
      .input('SoTietLyThuyet', sql.Int, Number(payload.soTietLyThuyet ?? 30))
      .input('SoTietThucHanh', sql.Int, Number(payload.soTietThucHanh ?? 15))
      .input('MaMonTienQuyet', sql.VarChar(20), payload.maMonTienQuyet || null)
      .input('TyLeGiuaKy', sql.Int, tyLeGiuaKy)
      .input('TyLeCuoiKy', sql.Int, tyLeCuoiKy)
      .input('NguoiCapNhat', sql.VarChar(30), payload.nguoiCapNhat || 'ND_PDT01');

    if (exists.recordset.length > 0) {
      await req.query(`
        UPDATE dbo.MonHoc
        SET
          MaKhoa = COALESCE(@MaKhoa, MaKhoa),
          TenMonHoc = @TenMonHoc,
          SoTinChi = @SoTinChi,
          SoTietLyThuyet = @SoTietLyThuyet,
          SoTietThucHanh = @SoTietThucHanh,
          MaMonTienQuyet = @MaMonTienQuyet,
          TyLeGiuaKy = @TyLeGiuaKy,
          TyLeCuoiKy = @TyLeCuoiKy,
          NguoiCapNhat = @NguoiCapNhat,
          NgayCapNhat = SYSDATETIME()
        WHERE MaMonHoc = @MaMonHoc
      `);
    } else {
      if (!payload.maKhoa) {
        return {
          ok: false,
          status: 400,
          message: 'Vui lòng chọn khoa cho môn học mới.',
        };
      }
      await req.query(`
        INSERT INTO dbo.MonHoc (
          MaMonHoc, MaKhoa, TenMonHoc, SoTinChi, SoTietLyThuyet, SoTietThucHanh,
          MaMonTienQuyet, TyLeGiuaKy, TyLeCuoiKy, NguoiCapNhat
        )
        VALUES (
          @MaMonHoc, @MaKhoa, @TenMonHoc, @SoTinChi, @SoTietLyThuyet, @SoTietThucHanh,
          @MaMonTienQuyet, @TyLeGiuaKy, @TyLeCuoiKy, @NguoiCapNhat
        )
      `);
    }

    return { ok: true, status: 200, message: 'Đã lưu học phần vào danh mục.' };
  }

  async deleteSubject(maMonHoc) {
    await this.ensureSchema();
    const pool = await getDbPool();

    const refRes = await pool
      .request()
      .input('MaMonHoc', sql.VarChar(20), maMonHoc)
      .query(`
        SELECT
          (SELECT COUNT(*) FROM dbo.ChuongTrinhKhung WHERE MaMonHoc = @MaMonHoc) AS CntCtk,
          (SELECT COUNT(*) FROM dbo.LopHocPhan WHERE MaMonHoc = @MaMonHoc) AS CntLhp
      `);

    const ref = refRes.recordset[0] || { CntCtk: 0, CntLhp: 0 };
    if (ref.CntCtk > 0 || ref.CntLhp > 0) {
      return {
        ok: false,
        status: 409,
        message:
          'Không thể xóa học phần gốc đang nằm trong Khung chương trình hoặc đã mở Lớp học phần.',
      };
    }

    const res = await pool
      .request()
      .input('MaMonHoc', sql.VarChar(20), maMonHoc)
      .query(`DELETE FROM dbo.MonHoc WHERE MaMonHoc = @MaMonHoc`);

    if (res.rowsAffected[0] === 0) {
      return { ok: false, status: 404, message: 'Không tìm thấy học phần.' };
    }

    return { ok: true, status: 200, message: 'Đã xóa học phần khỏi danh mục.' };
  }

  async saveCurriculumItem(payload) {
    await this.ensureSchema();
    const pool = await getDbPool();

    const majorExists = await pool
      .request()
      .input('MaNganh', sql.VarChar(20), payload.maNganh)
      .query(`SELECT 1 AS Ok FROM dbo.NganhHoc WHERE MaNganh = @MaNganh`);
    if (majorExists.recordset.length === 0) {
      return { ok: false, status: 404, message: 'Không tìm thấy ngành học.' };
    }

    const subjectExists = await pool
      .request()
      .input('MaMonHoc', sql.VarChar(20), payload.maMonHoc)
      .query(`SELECT 1 AS Ok FROM dbo.MonHoc WHERE MaMonHoc = @MaMonHoc`);
    if (subjectExists.recordset.length === 0) {
      return {
        ok: false,
        status: 404,
        message: 'Không tìm thấy học phần trong danh mục.',
      };
    }

    const existing = await pool
      .request()
      .input('MaNganh', sql.VarChar(20), payload.maNganh)
      .input('MaMonHoc', sql.VarChar(20), payload.maMonHoc)
      .query(`
        SELECT TOP 1 MaChuongTrinhKhung, HocKyDuKien
        FROM dbo.ChuongTrinhKhung
        WHERE MaNganh = @MaNganh AND MaMonHoc = @MaMonHoc
      `);

    const req = pool
      .request()
      .input('MaNganh', sql.VarChar(20), payload.maNganh)
      .input('MaMonHoc', sql.VarChar(20), payload.maMonHoc)
      .input('HocKyDuKien', sql.Int, Number(payload.hocKyDuKien))
      .input('BatBuoc', sql.Bit, payload.batBuoc ? 1 : 0);

    if (existing.recordset.length > 0) {
      req.input(
        'MaChuongTrinhKhung',
        sql.Int,
        existing.recordset[0].MaChuongTrinhKhung
      );
      await req.query(`
        UPDATE dbo.ChuongTrinhKhung
        SET
          HocKyDuKien = @HocKyDuKien,
          BatBuoc = @BatBuoc
        WHERE MaChuongTrinhKhung = @MaChuongTrinhKhung
      `);
      return {
        ok: true,
        status: 200,
        message: `Đã cập nhật học phần ${payload.maMonHoc} sang Học kỳ ${payload.hocKyDuKien} của ngành ${payload.maNganh}.`,
      };
    }

    await req.query(`
      INSERT INTO dbo.ChuongTrinhKhung (MaNganh, MaMonHoc, HocKyDuKien, BatBuoc)
      VALUES (@MaNganh, @MaMonHoc, @HocKyDuKien, @BatBuoc)
    `);

    return {
      ok: true,
      status: 201,
      message: `Đã thêm học phần ${payload.maMonHoc} vào Học kỳ ${payload.hocKyDuKien} của ngành ${payload.maNganh}.`,
    };
  }

  async deleteCurriculumItem(maChuongTrinhKhung) {
    await this.ensureSchema();
    const pool = await getDbPool();
    const id = Number(maChuongTrinhKhung);

    const res = await pool
      .request()
      .input('MaChuongTrinhKhung', sql.Int, id)
      .query(`
        DELETE FROM dbo.ChuongTrinhKhung
        WHERE MaChuongTrinhKhung = @MaChuongTrinhKhung
      `);

    if (res.rowsAffected[0] === 0) {
      return {
        ok: false,
        status: 404,
        message: 'Không tìm thấy học phần trong khung chương trình.',
      };
    }

    return {
      ok: true,
      status: 200,
      message: 'Đã xóa học phần khỏi học kỳ của khung chương trình.',
    };
  }
}

module.exports = new DanhMucKhungRepository();