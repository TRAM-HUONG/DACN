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

class TaiKhoanRepository {
  async findAll({ search = '', role = '', status = '' } = {}) {
    const pool = await getDbPool();
    const request = pool.request();

    let query = `
      SELECT
        nd.MaNguoiDung,
        nd.TenDangNhap,
        nd.MatKhau,
        nd.HoTen,
        nd.Email,
        nd.SoDienThoai,
        nd.VaiTro,
        nd.TrangThaiHoatDong,
        nd.NgayTao,
        sv.MaSinhVien,
        sv.MaLopHanhChinh,
        sv.TrangThaiHocTap,
        (
          SELECT STRING_AGG(phsv.MaSinhVien, ', ')
          FROM dbo.PhuHuynhSinhVien phsv
          WHERE phsv.MaPhuHuynh = nd.MaNguoiDung
        ) AS DanhSachMaSinhVienLienKet
      FROM dbo.NguoiDung nd
      LEFT JOIN dbo.SinhVien sv ON sv.MaNguoiDung = nd.MaNguoiDung
      WHERE 1 = 1
    `;

    if (search && search.trim() !== '') {
      request.input('Search', sql.NVarChar(150), `%${search.trim()}%`);
      query += `
        AND (
          nd.MaNguoiDung LIKE @Search
          OR nd.TenDangNhap LIKE @Search
          OR nd.HoTen LIKE @Search
          OR ISNULL(nd.Email, '') LIKE @Search
          OR ISNULL(sv.MaSinhVien, '') LIKE @Search
        )
      `;
    }

    if (role && role.trim() !== '' && role !== 'TatCa') {
      request.input('VaiTro', sql.VarChar(30), role.trim());
      query += ` AND nd.VaiTro = @VaiTro`;
    }

    if (status === '1' || status === '0') {
      request.input('TrangThaiHoatDong', sql.Bit, status === '1' ? 1 : 0);
      query += ` AND nd.TrangThaiHoatDong = @TrangThaiHoatDong`;
    }

    query += `
      ORDER BY
        CASE nd.VaiTro
          WHEN 'PhongDaoTao' THEN 1
          WHEN 'GiangVien' THEN 2
          WHEN 'CoVanHocTap' THEN 3
          WHEN 'SinhVien' THEN 4
          WHEN 'PhuHuynh' THEN 5
          ELSE 99
        END ASC,
        nd.NgayTao DESC,
        nd.MaNguoiDung ASC
    `;

    const result = await request.query(query);
    return result.recordset;
  }

  async findById(maNguoiDung) {
    const pool = await getDbPool();
    const result = await pool
      .request()
      .input('MaNguoiDung', sql.VarChar(30), maNguoiDung)
      .query(`
        SELECT
          nd.MaNguoiDung,
          nd.TenDangNhap,
          nd.MatKhau,
          nd.HoTen,
          nd.Email,
          nd.SoDienThoai,
          nd.VaiTro,
          nd.TrangThaiHoatDong,
          nd.NgayTao,
          sv.MaSinhVien,
          sv.MaLopHanhChinh,
          sv.TrangThaiHocTap
        FROM dbo.NguoiDung nd
        LEFT JOIN dbo.SinhVien sv ON sv.MaNguoiDung = nd.MaNguoiDung
        WHERE nd.MaNguoiDung = @MaNguoiDung
      `);
    return result.recordset[0] || null;
  }

  async existsByIdOrUsername(maNguoiDung, tenDangNhap) {
    const pool = await getDbPool();
    const result = await pool
      .request()
      .input('MaNguoiDung', sql.VarChar(30), maNguoiDung)
      .input('TenDangNhap', sql.VarChar(50), tenDangNhap)
      .query(`
        SELECT TOP 1 MaNguoiDung, TenDangNhap
        FROM dbo.NguoiDung
        WHERE MaNguoiDung = @MaNguoiDung OR TenDangNhap = @TenDangNhap
      `);
    return result.recordset[0] || null;
  }

  async getLopHanhChinhList() {
    const pool = await getDbPool();
    const result = await pool.request().query(`
      SELECT MaLopHanhChinh, TenLopHanhChinh, KhoaHoc, MaNganh
      FROM dbo.LopHanhChinh
      ORDER BY MaLopHanhChinh ASC
    `);
    return result.recordset;
  }

  async createAccount(payload) {
    const pool = await getDbPool();
    const transaction = new sql.Transaction(pool);

    await transaction.begin();
    try {
      const reqUser = new sql.Request(transaction);
      await reqUser
        .input('MaNguoiDung', sql.VarChar(30), payload.maNguoiDung)
        .input('TenDangNhap', sql.VarChar(50), payload.tenDangNhap)
        .input('MatKhau', sql.VarChar(255), payload.matKhau)
        .input('HoTen', sql.NVarChar(120), payload.hoTen)
        .input('Email', sql.VarChar(120), payload.email || null)
        .input('SoDienThoai', sql.VarChar(20), payload.soDienThoai || null)
        .input('VaiTro', sql.VarChar(30), payload.vaiTro)
        .input(
          'TrangThaiHoatDong',
          sql.Bit,
          payload.trangThaiHoatDong ? 1 : 0
        )
        .query(`
          INSERT INTO dbo.NguoiDung (
            MaNguoiDung, TenDangNhap, MatKhau, HoTen, Email, SoDienThoai, VaiTro, TrangThaiHoatDong
          )
          VALUES (
            @MaNguoiDung, @TenDangNhap, @MatKhau, @HoTen, @Email, @SoDienThoai, @VaiTro, @TrangThaiHoatDong
          )
        `);

      if (payload.vaiTro === 'SinhVien') {
        const maSv = (payload.maSinhVien || payload.tenDangNhap).trim();
        const reqSv = new sql.Request(transaction);
        await reqSv
          .input('MaSinhVien', sql.VarChar(20), maSv)
          .input('MaNguoiDung', sql.VarChar(30), payload.maNguoiDung)
          .input('MaLopHanhChinh', sql.VarChar(30), payload.maLopHanhChinh)
          .input(
            'TrangThaiHocTap',
            sql.NVarChar(30),
            payload.trangThaiHocTap || 'DangHoc'
          )
          .query(`
            INSERT INTO dbo.SinhVien (
              MaSinhVien, MaNguoiDung, MaLopHanhChinh, NgayNhapHoc, TrangThaiHocTap
            )
            VALUES (
              @MaSinhVien, @MaNguoiDung, @MaLopHanhChinh, CAST(SYSDATETIME() AS DATE), @TrangThaiHocTap
            )
          `);
      }

      if (
        payload.vaiTro === 'PhuHuynh' &&
        payload.maSinhVienLienKet &&
        payload.maSinhVienLienKet.trim() !== ''
      ) {
        const reqPh = new sql.Request(transaction);
        await reqPh
          .input('MaPhuHuynh', sql.VarChar(30), payload.maNguoiDung)
          .input('MaSinhVien', sql.VarChar(20), payload.maSinhVienLienKet.trim())
          .input(
            'MoiQuanHe',
            sql.NVarChar(30),
            payload.moiQuanHe || 'PhuHuynh'
          )
          .query(`
            IF EXISTS (SELECT 1 FROM dbo.SinhVien WHERE MaSinhVien = @MaSinhVien)
            AND NOT EXISTS (
              SELECT 1 FROM dbo.PhuHuynhSinhVien
              WHERE MaPhuHuynh = @MaPhuHuynh AND MaSinhVien = @MaSinhVien
            )
            BEGIN
              INSERT INTO dbo.PhuHuynhSinhVien (MaPhuHuynh, MaSinhVien, MoiQuanHe, LaLienHeChinh)
              VALUES (@MaPhuHuynh, @MaSinhVien, @MoiQuanHe, 1);
            END
          `);
      }

      await transaction.commit();
      return await this.findById(payload.maNguoiDung);
    } catch (err) {
      await transaction.rollback();
      throw err;
    }
  }

  async updateAccount(maNguoiDung, payload) {
    const pool = await getDbPool();
    const transaction = new sql.Transaction(pool);

    await transaction.begin();
    try {
      const reqUpdate = new sql.Request(transaction);
      await reqUpdate
        .input('MaNguoiDung', sql.VarChar(30), maNguoiDung)
        .input('HoTen', sql.NVarChar(120), payload.hoTen)
        .input('Email', sql.VarChar(120), payload.email || null)
        .input('SoDienThoai', sql.VarChar(20), payload.soDienThoai || null)
        .input('VaiTro', sql.VarChar(30), payload.vaiTro)
        .input(
          'TrangThaiHoatDong',
          sql.Bit,
          payload.trangThaiHoatDong ? 1 : 0
        )
        .query(`
          UPDATE dbo.NguoiDung
          SET
            HoTen = @HoTen,
            Email = @Email,
            SoDienThoai = @SoDienThoai,
            VaiTro = @VaiTro,
            TrangThaiHoatDong = @TrangThaiHoatDong
          WHERE MaNguoiDung = @MaNguoiDung
        `);

      if (
        payload.vaiTro === 'SinhVien' &&
        payload.maLopHanhChinh &&
        payload.maLopHanhChinh.trim() !== ''
      ) {
        const reqSv = new sql.Request(transaction);
        await reqSv
          .input('MaNguoiDung', sql.VarChar(30), maNguoiDung)
          .input('MaLopHanhChinh', sql.VarChar(30), payload.maLopHanhChinh.trim())
          .query(`
            UPDATE dbo.SinhVien
            SET MaLopHanhChinh = @MaLopHanhChinh
            WHERE MaNguoiDung = @MaNguoiDung
          `);
      }

      await transaction.commit();
      return await this.findById(maNguoiDung);
    } catch (err) {
      await transaction.rollback();
      throw err;
    }
  }

  async toggleStatus(maNguoiDung, trangThaiHoatDong) {
    const pool = await getDbPool();
    const result = await pool
      .request()
      .input('MaNguoiDung', sql.VarChar(30), maNguoiDung)
      .input('TrangThaiHoatDong', sql.Bit, trangThaiHoatDong ? 1 : 0)
      .query(`
        UPDATE dbo.NguoiDung
        SET TrangThaiHoatDong = @TrangThaiHoatDong
        WHERE MaNguoiDung = @MaNguoiDung
      `);
    return result.rowsAffected[0] > 0;
  }

  async resetPassword(maNguoiDung, matKhauMoi) {
    const pool = await getDbPool();
    const result = await pool
      .request()
      .input('MaNguoiDung', sql.VarChar(30), maNguoiDung)
      .input('MatKhau', sql.VarChar(255), matKhauMoi)
      .query(`
        UPDATE dbo.NguoiDung
        SET MatKhau = @MatKhau
        WHERE MaNguoiDung = @MaNguoiDung
      `);
    return result.rowsAffected[0] > 0;
  }
  async deleteAccount(maNguoiDung) {
    const pool = await getDbPool();
    const transaction = new sql.Transaction(pool);

    await transaction.begin();
    try {
      const reqCheck = new sql.Request(transaction);
      const checkRes = await reqCheck
        .input('MaNguoiDung', sql.VarChar(30), maNguoiDung)
        .query(`
          SELECT
            nd.MaNguoiDung,
            nd.VaiTro,
            sv.MaSinhVien,
            (SELECT COUNT(1) FROM dbo.LopHanhChinh WHERE MaCoVanHocTap = nd.MaNguoiDung) AS SoLopCVHT,
            (SELECT COUNT(1) FROM dbo.LopHocPhan WHERE MaGiangVien = nd.MaNguoiDung) AS SoLopGiangDay,
            (SELECT COUNT(1) FROM dbo.ThongBaoChinhThuc WHERE MaNguoiDang = nd.MaNguoiDung) AS SoThongBao,
            (SELECT COUNT(1) FROM dbo.CanhBaoHocTap WHERE MaNguoiGui = nd.MaNguoiDung) AS SoCanhBaoGui,
            (SELECT COUNT(1) FROM dbo.DonXinNghiHoc WHERE NguoiDuyet = nd.MaNguoiDung) AS SoDonDuyet,
            (SELECT COUNT(1) FROM dbo.DanhGiaGiangVien WHERE MaGiangVien = nd.MaNguoiDung OR MaNguoiDanhGia = nd.MaNguoiDung) AS SoDanhGia
          FROM dbo.NguoiDung nd
          LEFT JOIN dbo.SinhVien sv ON sv.MaNguoiDung = nd.MaNguoiDung
          WHERE nd.MaNguoiDung = @MaNguoiDung
        `);

      const info = checkRes.recordset[0];
      if (!info) {
        await transaction.rollback();
        return { ok: false, status: 404, message: 'Không tìm thấy tài khoản.' };
      }

      if (info.MaNguoiDung === 'ND_PDT01') {
        await transaction.rollback();
        return {
          ok: false,
          status: 400,
          message: 'Không thể xóa tài khoản quản trị mặc định (ND_PDT01).',
        };
      }

      if (
        info.SoLopCVHT > 0 ||
        info.SoLopGiangDay > 0 ||
        info.SoThongBao > 0 ||
        info.SoCanhBaoGui > 0 ||
        info.SoDonDuyet > 0 ||
        info.SoDanhGia > 0
      ) {
        await transaction.rollback();
        return {
          ok: false,
          status: 409,
          message:
            'Tài khoản đã phát sinh dữ liệu đào tạo/cảnh báo/lớp học. Nên dùng chức năng Khóa tài khoản thay vì xóa.',
        };
      }

      if (info.MaSinhVien) {
        const reqSvCheck = new sql.Request(transaction);
        const svCheckRes = await reqSvCheck
          .input('MaSinhVien', sql.VarChar(20), info.MaSinhVien)
          .query(`
            SELECT
              (SELECT COUNT(1) FROM dbo.KetQuaHocTap WHERE MaSinhVien = @MaSinhVien) AS SoKetQua,
              (SELECT COUNT(1) FROM dbo.ChiTietDiemDanh WHERE MaSinhVien = @MaSinhVien) AS SoDiemDanh,
              (SELECT COUNT(1) FROM dbo.DonXinNghiHoc WHERE MaSinhVien = @MaSinhVien) AS SoDonNghi,
              (SELECT COUNT(1) FROM dbo.TongKetHocKy WHERE MaSinhVien = @MaSinhVien) AS SoTongKet,
              (SELECT COUNT(1) FROM dbo.CanhBaoHocTap WHERE MaSinhVien = @MaSinhVien) AS SoCanhBao,
              (SELECT COUNT(1) FROM dbo.LichSuMoPhong WHERE MaSinhVien = @MaSinhVien) AS SoMoPhong
          `);
        const svStats = svCheckRes.recordset[0];
        if (
          svStats &&
          (svStats.SoKetQua > 0 ||
            svStats.SoDiemDanh > 0 ||
            svStats.SoDonNghi > 0 ||
            svStats.SoTongKet > 0 ||
            svStats.SoCanhBao > 0 ||
            svStats.SoMoPhong > 0)
        ) {
          await transaction.rollback();
          return {
            ok: false,
            status: 409,
            message:
              'Sinh viên đã có điểm, điểm danh, đơn nghỉ hoặc cảnh báo học tập. Nên Khóa tài khoản để bảo toàn dữ liệu.',
          };
        }

        const reqDelSvLinks = new sql.Request(transaction);
        await reqDelSvLinks
          .input('MaSinhVien', sql.VarChar(20), info.MaSinhVien)
          .query(`
            DELETE FROM dbo.CanhBaoPhuHuynh WHERE MaSinhVien = @MaSinhVien;
            DELETE FROM dbo.PhanHoiThongBao WHERE MaSinhVien = @MaSinhVien;
            DELETE FROM dbo.PhuHuynhSinhVien WHERE MaSinhVien = @MaSinhVien;
          `);

        const reqDelSv = new sql.Request(transaction);
        await reqDelSv
          .input('MaSinhVien', sql.VarChar(20), info.MaSinhVien)
          .query(`DELETE FROM dbo.SinhVien WHERE MaSinhVien = @MaSinhVien;`);
      }

      const reqDelUserLinks = new sql.Request(transaction);
      await reqDelUserLinks
        .input('MaNguoiDung', sql.VarChar(30), maNguoiDung)
        .query(`
          DELETE FROM dbo.CanhBaoPhuHuynh WHERE MaPhuHuynh = @MaNguoiDung;
          DELETE FROM dbo.PhanHoiThongBao WHERE MaNguoiNhan = @MaNguoiDung;
          DELETE FROM dbo.PhuHuynhSinhVien WHERE MaPhuHuynh = @MaNguoiDung;
          DELETE FROM dbo.LichNhacHen WHERE MaNguoiDung = @MaNguoiDung;
        `);

      const reqDelUser = new sql.Request(transaction);
      const delRes = await reqDelUser
        .input('MaNguoiDung', sql.VarChar(30), maNguoiDung)
        .query(`DELETE FROM dbo.NguoiDung WHERE MaNguoiDung = @MaNguoiDung;`);

      if (delRes.rowsAffected[0] === 0) {
        await transaction.rollback();
        return { ok: false, status: 404, message: 'Không tìm thấy tài khoản.' };
      }

      await transaction.commit();
      return { ok: true, status: 200, message: 'Đã xóa tài khoản thành công.' };
    } catch (err) {
      await transaction.rollback();
      throw err;
    }
  }
}

module.exports = new TaiKhoanRepository();