const db = require('../config/db');

async function getPool() {
  if (db.poolPromise) return await db.poolPromise;
  if (typeof db.getPool === 'function') return await db.getPool();
  return db;
}

const sql = db.sql || require('mssql');

class CoVanHocTapRepository {
  async findAdvisorByKey(rawKey) {
    const key = String(rawKey || '').trim();
    if (!key) return null;
    const pool = await getPool();
    const res = await pool
      .request()
      .input('Key', sql.VarChar(50), key)
      .query(`
        SELECT TOP 1 MaNguoiDung, HoTen, Email, SoDienThoai, VaiTro
        FROM dbo.NguoiDung
        WHERE TrangThaiHoatDong = 1
          AND (MaNguoiDung = @Key OR TenDangNhap = @Key)
      `);
    return res.recordset?.[0] || null;
  }

  async getClassesByAdvisor(maCoVan) {
    const pool = await getPool();
    const res = await pool
      .request()
      .input('MaCoVan', sql.VarChar(30), maCoVan)
      .query(`
        SELECT
          lhc.MaLopHanhChinh,
          lhc.TenLopHanhChinh,
          lhc.KhoaHoc,
          lhc.MaNganh,
          nh.TenNganh,
          nh.MaKhoa,
          k.TenKhoa,
          (SELECT COUNT(*) FROM dbo.SinhVien sv WHERE sv.MaLopHanhChinh = lhc.MaLopHanhChinh) AS SiSo
        FROM dbo.LopHanhChinh lhc
        LEFT JOIN dbo.NganhHoc nh ON nh.MaNganh = lhc.MaNganh
        LEFT JOIN dbo.Khoa k ON k.MaKhoa = nh.MaKhoa
        WHERE lhc.MaCoVanHocTap = @MaCoVan
        ORDER BY lhc.MaLopHanhChinh ASC
      `);
    return res.recordset || [];
  }

  async getClassOverviewData(maLopHanhChinh, maHocKy) {
    const pool = await getPool();
    const semFilter =
      maHocKy && String(maHocKy).trim() ? String(maHocKy).trim() : null;

    const [studentsRes, gradesRes, attRes, parentsRes, warningsRes] =
      await Promise.all([
        pool
          .request()
          .input('MaLop', sql.VarChar(30), maLopHanhChinh)
          .query(`
            SELECT
              sv.MaSinhVien,
              sv.MaNguoiDung,
              nd.HoTen AS HoTenSinhVien,
              nd.Email AS EmailSinhVien,
              nd.SoDienThoai AS SdtSinhVien,
              sv.MaLopHanhChinh,
              sv.TrangThaiHocTap,
              tk.MaHocKy AS HocKyTongKet,
              tk.SoTinChiDangKy,
              tk.SoTinChiDat,
              tk.SoTinChiNo,
              tk.SoTinChiTichLuy,
              tk.DiemGPA,
              tk.DiemCPA,
              tk.XepLoaiHocLuc
            FROM dbo.SinhVien sv
            INNER JOIN dbo.NguoiDung nd ON nd.MaNguoiDung = sv.MaNguoiDung
            OUTER APPLY (
              SELECT TOP 1 *
              FROM dbo.TongKetHocKy t
              WHERE t.MaSinhVien = sv.MaSinhVien
              ORDER BY t.MaHocKy DESC
            ) tk
            WHERE sv.MaLopHanhChinh = @MaLop
            ORDER BY sv.MaSinhVien ASC
          `),
        pool
          .request()
          .input('MaLop', sql.VarChar(30), maLopHanhChinh)
          .input('MaHocKy', sql.VarChar(20), semFilter)
          .query(`
            SELECT
              kq.MaKetQua,
              kq.MaSinhVien,
              kq.MaLopHocPhan,
              lhp.MaHocKy,
              lhp.MaMonHoc,
              mh.TenMonHoc,
              mh.SoTinChi,
              kq.DiemGiuaKy,
              kq.DiemCuoiKy,
              kq.DiemTongKet,
              kq.DiemChu,
              kq.DiemHe4,
              kq.TrangThaiMon
            FROM dbo.KetQuaHocTap kq
            INNER JOIN dbo.SinhVien sv ON sv.MaSinhVien = kq.MaSinhVien
            INNER JOIN dbo.LopHocPhan lhp ON lhp.MaLopHocPhan = kq.MaLopHocPhan
            INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
            WHERE sv.MaLopHanhChinh = @MaLop
              AND (@MaHocKy IS NULL OR lhp.MaHocKy = @MaHocKy)
            ORDER BY lhp.MaHocKy DESC, mh.MaMonHoc ASC
          `),
        pool
          .request()
          .input('MaLop', sql.VarChar(30), maLopHanhChinh)
          .input('MaHocKy', sql.VarChar(20), semFilter)
          .query(`
            WITH BuoiLop AS (
              SELECT
                lhp.MaLopHocPhan,
                lhp.MaHocKy,
                lhp.MaMonHoc,
                mh.TenMonHoc,
                COUNT(DISTINCT bh.MaBuoiHoc) AS TongSoBuoi
              FROM dbo.LopHocPhan lhp
              INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
              LEFT JOIN dbo.BuoiHoc bh ON bh.MaLopHocPhan = lhp.MaLopHocPhan
              GROUP BY lhp.MaLopHocPhan, lhp.MaHocKy, lhp.MaMonHoc, mh.TenMonHoc
            )
            SELECT
              kq.MaSinhVien,
              bl.MaLopHocPhan,
              bl.MaHocKy,
              bl.MaMonHoc,
              bl.TenMonHoc,
              bl.TongSoBuoi,
              SUM(CASE WHEN dd.TrangThai = 'CoMat' THEN 1 ELSE 0 END) AS SoBuoiCoMat,
              SUM(CASE WHEN dd.TrangThai = 'DiTre' THEN 1 ELSE 0 END) AS SoBuoiDiTre,
              SUM(CASE WHEN dd.TrangThai = 'VangCoPhep' THEN 1 ELSE 0 END) AS SoBuoiVangCoPhep,
              SUM(CASE WHEN dd.TrangThai = 'VangKhongPhep' THEN 1 ELSE 0 END) AS SoBuoiVangKhongPhep,
              SUM(CASE WHEN dd.TrangThai IN ('VangKhongPhep', 'VangCoPhep') THEN 1 ELSE 0 END) AS TongBuoiNghi
            FROM dbo.KetQuaHocTap kq
            INNER JOIN dbo.SinhVien sv ON sv.MaSinhVien = kq.MaSinhVien
            INNER JOIN BuoiLop bl ON bl.MaLopHocPhan = kq.MaLopHocPhan
            LEFT JOIN dbo.BuoiHoc bh ON bh.MaLopHocPhan = bl.MaLopHocPhan
            LEFT JOIN dbo.ChiTietDiemDanh dd
              ON dd.MaBuoiHoc = bh.MaBuoiHoc AND dd.MaSinhVien = kq.MaSinhVien
            WHERE sv.MaLopHanhChinh = @MaLop
              AND (@MaHocKy IS NULL OR bl.MaHocKy = @MaHocKy)
            GROUP BY
              kq.MaSinhVien, bl.MaLopHocPhan, bl.MaHocKy,
              bl.MaMonHoc, bl.TenMonHoc, bl.TongSoBuoi
          `),
        pool
          .request()
          .input('MaLop', sql.VarChar(30), maLopHanhChinh)
          .query(`
            SELECT
              phs.MaSinhVien,
              phs.MaPhuHuynh,
              nd.HoTen AS HoTenPhuHuynh,
              nd.SoDienThoai AS SdtPhuHuynh,
              phs.MoiQuanHe
            FROM dbo.PhuHuynhSinhVien phs
            INNER JOIN dbo.SinhVien sv ON sv.MaSinhVien = phs.MaSinhVien
            INNER JOIN dbo.NguoiDung nd ON nd.MaNguoiDung = phs.MaPhuHuynh
            WHERE sv.MaLopHanhChinh = @MaLop
          `),
        pool
          .request()
          .input('MaLop', sql.VarChar(30), maLopHanhChinh)
          .query(`
            SELECT TOP 50
              cb.MaCanhBao,
              cb.MaSinhVien,
              nd.HoTen AS HoTenSinhVien,
              cb.MaHocKy,
              cb.LoaiCanhBao,
              cb.PhanLoaiVanDe,
              cb.MucCanhBao,
              cb.TieuDe,
              cb.LyDo,
              cb.MaMonHoc,
              cb.GuiPhuHuynh,
              cb.NgayTao,
              (SELECT COUNT(*) FROM dbo.CanhBaoPhuHuynh cbp WHERE cbp.MaCanhBao = cb.MaCanhBao) AS SoPhuHuynhDaNhan,
              (SELECT TOP 1 cbp.PhanHoiPhuHuynh FROM dbo.CanhBaoPhuHuynh cbp WHERE cbp.MaCanhBao = cb.MaCanhBao AND cbp.PhanHoiPhuHuynh IS NOT NULL) AS PhanHoiPhuHuynh
            FROM dbo.CanhBaoHocTap cb
            INNER JOIN dbo.SinhVien sv ON sv.MaSinhVien = cb.MaSinhVien
            INNER JOIN dbo.NguoiDung nd ON nd.MaNguoiDung = sv.MaNguoiDung
            WHERE sv.MaLopHanhChinh = @MaLop
            ORDER BY cb.NgayTao DESC, cb.MaCanhBao DESC
          `),
      ]);

    return {
      students: studentsRes.recordset || [],
      grades: gradesRes.recordset || [],
      attendance: attRes.recordset || [],
      parents: parentsRes.recordset || [],
      warningsSent: warningsRes.recordset || [],
    };
  }

  async createScoreWarning({
    maCoVan,
    maSinhVien,
    maHocKy,
    mucCanhBao,
    tieuDe,
    lyDo,
    maMonHoc,
    maLopHocPhan,
    guiPhuHuynh,
  }) {
    const pool = await getPool();
    const tx = new sql.Transaction(pool);
    await tx.begin();

    try {
      const svInfoRes = await new sql.Request(tx)
        .input('MaSinhVien', sql.VarChar(20), maSinhVien)
        .query(`
          SELECT TOP 1 sv.MaSinhVien, sv.MaNguoiDung, nd.HoTen
          FROM dbo.SinhVien sv
          INNER JOIN dbo.NguoiDung nd ON nd.MaNguoiDung = sv.MaNguoiDung
          WHERE sv.MaSinhVien = @MaSinhVien
        `);
      const svInfo = svInfoRes.recordset?.[0] || null;
      const studentUserCode = svInfo?.MaNguoiDung || null;

      const semKey =
        maHocKy && String(maHocKy).trim() && String(maHocKy).trim() !== 'ALL'
          ? String(maHocKy).trim()
          : null;

      const gradesRes = await new sql.Request(tx)
        .input('MaSinhVien', sql.VarChar(20), maSinhVien)
        .input('MaHocKy', sql.VarChar(20), semKey)
        .query(`
          SELECT
            lhp.MaHocKy,
            mh.MaMonHoc,
            mh.TenMonHoc,
            mh.SoTinChi,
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
            AND (@MaHocKy IS NULL OR lhp.MaHocKy = @MaHocKy)
          ORDER BY lhp.MaHocKy DESC, mh.MaMonHoc ASC
        `);

      const gradesList = gradesRes.recordset || [];
      const failedCourses = gradesList.filter((g) => {
        const st = String(g.TrangThaiMon || '').toLowerCase();
        const total =
          g.DiemTongKet !== null && g.DiemTongKet !== undefined
            ? Number(g.DiemTongKet)
            : null;
        return (
          st === 'rotmon' ||
          st === 'nomon' ||
          String(g.DiemChu || '').toUpperCase() === 'F' ||
          (total !== null && !Number.isNaN(total) && total < 4.0)
        );
      });

      const hasFailedCourse = failedCourses.length > 0;
      const statusSummary = hasFailedCourse
        ? `RỚT MÔN (${failedCourses.length} môn: ${failedCourses
            .map((m) => `${m.MaMonHoc} - ${m.TenMonHoc}`)
            .join(', ')})`
        : 'KHÔNG RỚT MÔN';

      const gradeLines = gradesList.map(
        (g) =>
          `- [${g.MaHocKy}] ${g.MaMonHoc} - ${g.TenMonHoc} (${g.SoTinChi} TC): GK ${g.DiemGiuaKy ?? '-'} | CK ${g.DiemCuoiKy ?? '-'} | TK ${g.DiemTongKet ?? '-'} (${g.DiemChu ?? '-'}) [${g.TrangThaiMon || 'DangHoc'}]`
      );

      const finalLyDo = [
        lyDo,
        `Tình trạng học tập (${semKey || 'Tất cả HK'}): ${statusSummary}.`,
        gradeLines.length
          ? `Bảng điểm đính kèm:\n${gradeLines.join('\n')}`
          : 'Bảng điểm đính kèm: Chưa có dữ liệu điểm cho học kỳ này.',
      ]
        .filter(Boolean)
        .join('\n\n')
        .slice(0, 500);

      const insertCb = await new sql.Request(tx)
        .input('MaSinhVien', sql.VarChar(20), maSinhVien)
        .input('MaHocKy', sql.VarChar(20), semKey)
        .input('LoaiCanhBao', sql.VarChar(30), 'ThuCoVanHocTap')
        .input('PhanLoaiVanDe', sql.NVarChar(50), 'DiemVaKeHoachHocTap')
        .input('MucCanhBao', sql.NVarChar(50), mucCanhBao)
        .input('TieuDe', sql.NVarChar(255), tieuDe)
        .input('LyDo', sql.NVarChar(sql.MAX), finalLyDo)
        .input('MaNguoiGui', sql.VarChar(30), maCoVan)
        .input('MaMonHoc', sql.VarChar(20), maMonHoc)
        .input('MaLopHocPhan', sql.VarChar(30), maLopHocPhan)
        .input('GuiPhuHuynh', sql.Bit, guiPhuHuynh)
        .query(`
          INSERT INTO dbo.CanhBaoHocTap (
            MaSinhVien, MaHocKy, LoaiCanhBao, PhanLoaiVanDe, MucCanhBao,
            TieuDe, LyDo, MaNguoiGui, MaMonHoc, MaLopHocPhan,
            GuiPhuHuynh, DaDoc, DaXuLy
          )
          OUTPUT INSERTED.MaCanhBao
          VALUES (
            @MaSinhVien, @MaHocKy, @LoaiCanhBao, @PhanLoaiVanDe, @MucCanhBao,
            @TieuDe, @LyDo, @MaNguoiGui, @MaMonHoc, @MaLopHocPhan,
            @GuiPhuHuynh, 0, 0
          )
        `);

      const maCanhBao = insertCb.recordset[0].MaCanhBao;
      let parentCount = 0;
      const parentUserCodes = [];

      if (guiPhuHuynh === 1) {
        const parentRes = await new sql.Request(tx)
          .input('MaSinhVien', sql.VarChar(20), maSinhVien)
          .query(`
            SELECT MaPhuHuynh
            FROM dbo.PhuHuynhSinhVien
            WHERE MaSinhVien = @MaSinhVien
          `);

        for (const p of parentRes.recordset || []) {
          parentUserCodes.push(p.MaPhuHuynh);
          await new sql.Request(tx)
            .input('MaCanhBao', sql.Int, maCanhBao)
            .input('MaPhuHuynh', sql.VarChar(30), p.MaPhuHuynh)
            .input('MaSinhVien', sql.VarChar(20), maSinhVien)
            .query(`
              MERGE dbo.CanhBaoPhuHuynh AS target
              USING (SELECT @MaCanhBao AS MaCanhBao, @MaPhuHuynh AS MaPhuHuynh) AS src
              ON (target.MaCanhBao = src.MaCanhBao AND target.MaPhuHuynh = src.MaPhuHuynh)
              WHEN NOT MATCHED THEN
                INSERT (MaCanhBao, MaPhuHuynh, MaSinhVien, DaDoc)
                VALUES (@MaCanhBao, @MaPhuHuynh, @MaSinhVien, 0);
            `);
          parentCount += 1;
        }
      }

      await tx.commit();
      return {
        maCanhBao,
        parentCount,
        studentUserCode,
        parentUserCodes,
        hasFailedCourse,
        failedCourseCount: failedCourses.length,
        statusSummary,
        gradesSummary: gradesList,
      };
    } catch (err) {
      await tx.rollback();
      throw err;
    }
  }
}

module.exports = new CoVanHocTapRepository();