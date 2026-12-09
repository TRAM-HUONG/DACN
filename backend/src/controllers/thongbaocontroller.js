const db = require('../config/db');
const { dispatchAcademicNotification } = require('../services/notificationRealtime');

async function getPool() {
  if (db.poolPromise) return await db.poolPromise;
  if (typeof db.getPool === 'function') return await db.getPool();
  return db;
}

const sql = db.sql || require('mssql');

function extractSemesterTag(rawContent) {
  const text = String(rawContent || '');
  const match = text.match(/^\[HK:([A-Za-z0-9_-]+)\]\s*/);
  if (match) {
    return {
      maHocKy: match[1].trim(),
      cleanContent: text.slice(match[0].length),
    };
  }
  return {
    maHocKy: null,
    cleanContent: text,
  };
}

function normalizeNoticeType(raw) {
  const val = String(raw || '').trim();
  if (val === 'GiangVienCvht') return 'GiangVienCvht';
  if (val === 'DiemDanhCamThi') return 'DiemDanhCamThi';
  return 'ThoiKhoaBieu';
}

function filterBySemester(items, maHocKy) {
  const list = Array.isArray(items) ? items : [];
  if (!list.length) return [];
  if (maHocKy) {
    return list.filter(
      (item) =>
        String(item.MaHocKy || '').trim().toLowerCase() ===
        String(maHocKy).trim().toLowerCase()
    );
  }
  const latestSem = String(list[0].MaHocKy || '').trim();
  return list.filter((item) => String(item.MaHocKy || '').trim() === latestSem);
}

async function insertTargetedRecipients(
  pool,
  {
    maThongBao,
    doiTuongNhan,
    loaiThongBao,
    maLopHanhChinh,
    maHocKy,
    chiGuiNguoiCanhBao = true,
  }
) {
  const cteBase = `
    WITH ThongKeBuoi AS (
      SELECT MaLopHocPhan, COUNT(DISTINCT MaBuoiHoc) AS TongSoBuoi
      FROM dbo.BuoiHoc
      GROUP BY MaLopHocPhan
    ),
    CanhBaoChuyenCanSV AS (
      SELECT DISTINCT
        kq.MaSinhVien
      FROM dbo.KetQuaHocTap kq
      INNER JOIN dbo.LopHocPhan lhp ON lhp.MaLopHocPhan = kq.MaLopHocPhan
      LEFT JOIN ThongKeBuoi tb ON tb.MaLopHocPhan = lhp.MaLopHocPhan
      LEFT JOIN dbo.BuoiHoc bh ON bh.MaLopHocPhan = lhp.MaLopHocPhan
      LEFT JOIN dbo.ChiTietDiemDanh dd
        ON dd.MaBuoiHoc = bh.MaBuoiHoc AND dd.MaSinhVien = kq.MaSinhVien
      WHERE (@MaHocKy IS NULL OR lhp.MaHocKy = @MaHocKy)
      GROUP BY kq.MaSinhVien, lhp.MaLopHocPhan, tb.TongSoBuoi
      HAVING
        SUM(CASE WHEN dd.TrangThai = 'VangKhongPhep' THEN 1 ELSE 0 END) >= 2
        OR SUM(CASE WHEN dd.TrangThai IN ('VangKhongPhep', 'VangCoPhep') THEN 1 ELSE 0 END) >= 1
        OR SUM(CASE WHEN dd.TrangThai = 'DiTre' THEN 1 ELSE 0 END) >= 2
    ),
    SinhVienCoHocKy AS (
      SELECT DISTINCT kq.MaSinhVien
      FROM dbo.KetQuaHocTap kq
      INNER JOIN dbo.LopHocPhan lhp ON lhp.MaLopHocPhan = kq.MaLopHocPhan
      WHERE (@MaHocKy IS NULL OR lhp.MaHocKy = @MaHocKy)
    ),
    SinhVienNhan AS (
      SELECT
        sv.MaSinhVien,
        sv.MaNguoiDung
      FROM dbo.SinhVien sv
      INNER JOIN dbo.NguoiDung nd ON nd.MaNguoiDung = sv.MaNguoiDung
      WHERE (@MaLopHanhChinh IS NULL OR sv.MaLopHanhChinh = @MaLopHanhChinh)
        AND (
          @LoaiThongBao <> 'DiemDanhCamThi'
          OR @ChiGuiNguoiCanhBao = 0
          OR EXISTS (SELECT 1 FROM CanhBaoChuyenCanSV cb WHERE cb.MaSinhVien = sv.MaSinhVien)
        )
        AND (
          @LoaiThongBao = 'DiemDanhCamThi'
          OR @MaHocKy IS NULL
          OR EXISTS (SELECT 1 FROM SinhVienCoHocKy sh WHERE sh.MaSinhVien = sv.MaSinhVien)
        )
    )
  `;

  if (['SinhVien', 'TatCa'].includes(doiTuongNhan)) {
    await pool
      .request()
      .input('MaThongBao', sql.Int, maThongBao)
      .input('LoaiThongBao', sql.VarChar(30), loaiThongBao)
      .input('MaLopHanhChinh', sql.VarChar(30), maLopHanhChinh)
      .input('MaHocKy', sql.VarChar(20), maHocKy)
      .input('ChiGuiNguoiCanhBao', sql.Bit, chiGuiNguoiCanhBao ? 1 : 0)
      .query(`
        ${cteBase}
        INSERT INTO dbo.PhanHoiThongBao (MaThongBao, MaNguoiNhan, VaiTroNguoiGui, MaSinhVien, DaDoc)
        SELECT DISTINCT
          @MaThongBao,
          svn.MaNguoiDung,
          'SinhVien',
          svn.MaSinhVien,
          0
        FROM SinhVienNhan svn
        WHERE NOT EXISTS (
          SELECT 1
          FROM dbo.PhanHoiThongBao p
          WHERE p.MaThongBao = @MaThongBao
            AND p.MaNguoiNhan = svn.MaNguoiDung
        );
      `);
  }

  if (['PhuHuynh', 'TatCa'].includes(doiTuongNhan)) {
    await pool
      .request()
      .input('MaThongBao', sql.Int, maThongBao)
      .input('LoaiThongBao', sql.VarChar(30), loaiThongBao)
      .input('MaLopHanhChinh', sql.VarChar(30), maLopHanhChinh)
      .input('MaHocKy', sql.VarChar(20), maHocKy)
      .input('ChiGuiNguoiCanhBao', sql.Bit, chiGuiNguoiCanhBao ? 1 : 0)
      .query(`
        ${cteBase}
        INSERT INTO dbo.PhanHoiThongBao (MaThongBao, MaNguoiNhan, VaiTroNguoiGui, MaSinhVien, DaDoc)
        SELECT DISTINCT
          @MaThongBao,
          phsv.MaPhuHuynh,
          'PhuHuynh',
          svn.MaSinhVien,
          0
        FROM SinhVienNhan svn
        INNER JOIN dbo.PhuHuynhSinhVien phsv ON phsv.MaSinhVien = svn.MaSinhVien
        INNER JOIN dbo.NguoiDung ph ON ph.MaNguoiDung = phsv.MaPhuHuynh
        WHERE NOT EXISTS (
          SELECT 1
          FROM dbo.PhanHoiThongBao p
          WHERE p.MaThongBao = @MaThongBao
            AND p.MaNguoiNhan = phsv.MaPhuHuynh
            AND ISNULL(p.MaSinhVien, '') = svn.MaSinhVien
        );
      `);
  }
}

class ThongBaoController {
  getClasses = async (req, res) => {
    try {
      const pool = await getPool();
      const result = await pool.request().query(`
        SELECT
          MaLopHanhChinh,
          TenLopHanhChinh,
          KhoaHoc,
          MaNganh
        FROM dbo.LopHanhChinh
        ORDER BY MaLopHanhChinh ASC
      `);

      return res.status(200).json({
        success: true,
        classes: result.recordset || [],
      });
    } catch (error) {
      console.error('Lỗi lấy danh sách lớp hành chính:', error);
      return res.status(500).json({
        success: false,
        message: 'Không tải được danh sách lớp hành chính từ CSDL.',
      });
    }
  };

  getSemesters = async (req, res) => {
    try {
      const pool = await getPool();
      const result = await pool.request().query(`
        SELECT
          MaHocKy,
          TenHocKy,
          NamHoc,
          NgayBatDau,
          NgayKetThuc,
          TrangThaiHocKy
        FROM dbo.HocKy
        ORDER BY
          CASE WHEN TrangThaiHocKy = N'DangDienRa' THEN 0 ELSE 1 END,
          MaHocKy DESC
      `);

      return res.status(200).json({
        success: true,
        semesters: result.recordset || [],
      });
    } catch (error) {
      console.error('Lỗi lấy danh sách học kỳ:', error);
      return res.status(500).json({
        success: false,
        message: 'Không tải được danh sách học kỳ từ CSDL.',
      });
    }
  };

  getAllForPhongDaoTao = async (req, res) => {
    try {
      const pool = await getPool();
      const [noticesRes, repliesRes, semestersRes, attendanceRes] =
        await Promise.all([
          pool.request().query(`
            SELECT
              tb.MaThongBao,
              tb.TieuDe,
              tb.NoiDung,
              tb.LoaiThongBao,
              tb.DoiTuongNhan,
              tb.MaLopHanhChinh,
              tb.MaNguoiDang,
              nd.HoTen AS NguoiDang,
              tb.NgayDang
            FROM dbo.ThongBaoChinhThuc tb
            LEFT JOIN dbo.NguoiDung nd ON nd.MaNguoiDung = tb.MaNguoiDang
            ORDER BY tb.NgayDang DESC, tb.MaThongBao DESC
          `),
          pool.request().query(`
            SELECT
              MaPhanHoi,
              MaThongBao,
              MaNguoiNhan,
              VaiTroNguoiGui,
              MaSinhVien,
              DaDoc,
              NgayDoc,
              NoiDungPhanHoi,
              NgayPhanHoi
            FROM dbo.PhanHoiThongBao
            ORDER BY MaPhanHoi DESC
          `),
          pool.request().query(`SELECT MaHocKy, TenHocKy FROM dbo.HocKy`),
          pool.request().query(`
            WITH ThongKeBuoiHoc AS (
              SELECT MaLopHocPhan, COUNT(DISTINCT MaBuoiHoc) AS TongSoBuoi
              FROM dbo.BuoiHoc
              GROUP BY MaLopHocPhan
            ),
            ThongKeSV AS (
              SELECT
                kq.MaSinhVien,
                lhp.MaLopHocPhan,
                lhp.MaHocKy,
                lhp.MaLopHanhChinh,
                mh.MaMonHoc,
                mh.TenMonHoc,
                lhp.TenNhom,
                ISNULL(tbh.TongSoBuoi, 0) AS TongSoBuoi,
                SUM(CASE WHEN dd.TrangThai = 'CoMat' THEN 1 ELSE 0 END) AS SoBuoiCoMat,
                SUM(CASE WHEN dd.TrangThai = 'DiTre' THEN 1 ELSE 0 END) AS SoBuoiDiTre,
                SUM(CASE WHEN dd.TrangThai = 'VangCoPhep' THEN 1 ELSE 0 END) AS SoBuoiVangCoPhep,
                SUM(CASE WHEN dd.TrangThai = 'VangKhongPhep' THEN 1 ELSE 0 END) AS SoBuoiVangKhongPhep,
                SUM(CASE WHEN dd.TrangThai IN ('VangKhongPhep', 'VangCoPhep') THEN 1 ELSE 0 END) AS TongBuoiNghi
              FROM dbo.KetQuaHocTap kq
              INNER JOIN dbo.LopHocPhan lhp ON lhp.MaLopHocPhan = kq.MaLopHocPhan
              INNER JOIN dbo.MonHoc mh ON mh.MaMonHoc = lhp.MaMonHoc
              LEFT JOIN ThongKeBuoiHoc tbh ON tbh.MaLopHocPhan = lhp.MaLopHocPhan
              LEFT JOIN dbo.BuoiHoc bh ON bh.MaLopHocPhan = lhp.MaLopHocPhan
              LEFT JOIN dbo.ChiTietDiemDanh dd
                ON dd.MaBuoiHoc = bh.MaBuoiHoc AND dd.MaSinhVien = kq.MaSinhVien
              GROUP BY
                kq.MaSinhVien, lhp.MaLopHocPhan, lhp.MaHocKy, lhp.MaLopHanhChinh,
                mh.MaMonHoc, mh.TenMonHoc, lhp.TenNhom, tbh.TongSoBuoi
            )
            SELECT
              t.MaSinhVien,
              nd.HoTen AS TenSinhVien,
              t.MaLopHanhChinh,
              t.MaHocKy,
              t.MaLopHocPhan,
              t.MaMonHoc,
              t.TenMonHoc,
              t.TenNhom,
              t.TongSoBuoi,
              t.SoBuoiCoMat,
              t.SoBuoiDiTre,
              t.SoBuoiVangCoPhep,
              t.SoBuoiVangKhongPhep,
              t.TongBuoiNghi,
              CASE
                WHEN t.SoBuoiVangKhongPhep >= 2
                     OR t.TongBuoiNghi >= 3
                     OR (t.TongSoBuoi > 0 AND (t.TongBuoiNghi * 100.0 / t.TongSoBuoi) >= 30.0)
                  THEN N'CamThi'
                WHEN t.TongBuoiNghi >= 1 OR t.SoBuoiDiTre >= 2
                  THEN N'CanhBaoNghiNhieu'
                ELSE N'BinhThuong'
              END AS TrangThaiChuyenCan
            FROM ThongKeSV t
            INNER JOIN dbo.SinhVien sv ON sv.MaSinhVien = t.MaSinhVien
            INNER JOIN dbo.NguoiDung nd ON nd.MaNguoiDung = sv.MaNguoiDung
            ORDER BY t.MaHocKy DESC, t.MaSinhVien ASC, t.MaMonHoc ASC
          `),
        ]);

      const semNameMap = new Map(
        (semestersRes.recordset || []).map((s) => [
          String(s.MaHocKy).trim(),
          s.TenHocKy,
        ])
      );

      const replyMap = new Map();
      for (const r of repliesRes.recordset || []) {
        const list = replyMap.get(r.MaThongBao) || [];
        list.push(r);
        replyMap.set(r.MaThongBao, list);
      }

      const allAttendance = attendanceRes.recordset || [];
      const bannedStudentsAll = allAttendance.filter(
        (r) => r.TrangThaiChuyenCan === 'CamThi'
      );

      const notices = (noticesRes.recordset || []).map((n) => {
        const { maHocKy, cleanContent } = extractSemesterTag(n.NoiDung);
        const replies = replyMap.get(n.MaThongBao) || [];

        const scopedAttendance = allAttendance.filter((row) => {
          const matchSem =
            !maHocKy ||
            String(row.MaHocKy || '').trim().toLowerCase() ===
              maHocKy.toLowerCase();
          const matchClass =
            !n.MaLopHanhChinh ||
            String(row.MaLopHanhChinh || '').trim() ===
              String(n.MaLopHanhChinh || '').trim();
          return matchSem && matchClass;
        });

        return {
          ...n,
          NoiDung: cleanContent,
          MaHocKy: maHocKy,
          TenHocKy: maHocKy ? semNameMap.get(maHocKy) || null : null,
          phanHoi: replies,
          tongHopDiemDanh: scopedAttendance,
          danhSachCamThi: scopedAttendance.filter(
            (r) => r.TrangThaiChuyenCan === 'CamThi'
          ),
          danhSachNghiNhieu: scopedAttendance.filter(
            (r) => r.TrangThaiChuyenCan !== 'BinhThuong'
          ),
        };
      });

      return res.status(200).json({
        success: true,
        notices,
        bannedStudents: bannedStudentsAll,
      });
    } catch (error) {
      console.error('Lỗi lấy danh sách thông báo PDT:', error);
      return res.status(500).json({
        success: false,
        message: 'Lỗi hệ thống khi tải danh sách thông báo.',
      });
    }
  };

  createByPhongDaoTao = async (req, res) => {
    try {
      const tieuDe = (req.body.TieuDe || req.body.tieuDe || '').trim();
      const rawNoiDung = (req.body.NoiDung || req.body.noiDung || '').trim();
      const loaiThongBao = normalizeNoticeType(
        req.body.LoaiThongBao || req.body.loaiThongBao
      );

      const rawAudience = (
        req.body.DoiTuongNhan ||
        req.body.doiTuongNhan ||
        'TatCa'
      ).trim();
      const doiTuongNhan = ['SinhVien', 'PhuHuynh', 'TatCa'].includes(rawAudience)
        ? rawAudience
        : 'TatCa';

      const rawClass =
        req.body.MaLopHanhChinh ?? req.body.maLopHanhChinh ?? null;
      const maLopHanhChinh =
        rawClass && String(rawClass).trim() !== ''
          ? String(rawClass).trim()
          : null;

      const rawSemester = req.body.MaHocKy ?? req.body.maHocKy ?? null;
      const maHocKy =
        rawSemester && String(rawSemester).trim() !== ''
          ? String(rawSemester).trim()
          : null;

      const rawSender = (
        req.body.MaNguoiDang ||
        req.body.maNguoiDang ||
        'ND_PDT01'
      ).trim();

      const chiGuiNguoiCanhBao =
        req.body.chiGuiNguoiCanhBao === false ? false : true;

      if (!tieuDe || !rawNoiDung) {
        return res.status(400).json({
          success: false,
          message: 'Vui lòng nhập đầy đủ tiêu đề và nội dung thông báo.',
        });
      }

      const pool = await getPool();

      if (maHocKy) {
        const hkCheck = await pool
          .request()
          .input('MaHocKy', sql.VarChar(20), maHocKy)
          .query(
            `SELECT TOP 1 MaHocKy FROM dbo.HocKy WHERE MaHocKy = @MaHocKy`
          );
        if (!hkCheck.recordset?.length) {
          return res.status(400).json({
            success: false,
            message: `Mã học kỳ "${maHocKy}" không tồn tại trong CSDL.`,
          });
        }
      }

      const senderRes = await pool
        .request()
        .input('Sender', sql.VarChar(30), rawSender)
        .query(`
          SELECT TOP 1 MaNguoiDung
          FROM dbo.NguoiDung
          WHERE MaNguoiDung = @Sender OR TenDangNhap = @Sender
        `);
      const maNguoiDang = senderRes.recordset?.[0]?.MaNguoiDung || 'ND_PDT01';

      const noiDungLuuDb = maHocKy
        ? `[HK:${maHocKy}] ${rawNoiDung}`
        : rawNoiDung;

      const inserted = await pool
        .request()
        .input('TieuDe', sql.NVarChar(200), tieuDe)
        .input('NoiDung', sql.NVarChar(sql.MAX), noiDungLuuDb)
        .input('LoaiThongBao', sql.VarChar(30), loaiThongBao)
        .input('DoiTuongNhan', sql.VarChar(30), doiTuongNhan)
        .input('MaLopHanhChinh', sql.VarChar(30), maLopHanhChinh)
        .input('MaNguoiDang', sql.VarChar(30), maNguoiDang)
        .query(`
          INSERT INTO dbo.ThongBaoChinhThuc (
            TieuDe, NoiDung, LoaiThongBao, DoiTuongNhan, MaLopHanhChinh, MaNguoiDang, NgayDang
          )
          OUTPUT INSERTED.MaThongBao
          VALUES (
            @TieuDe, @NoiDung, @LoaiThongBao, @DoiTuongNhan, @MaLopHanhChinh, @MaNguoiDang, SYSDATETIME()
          )
        `);

      const maThongBao = inserted.recordset?.[0]?.MaThongBao;

      if (maThongBao) {
        await insertTargetedRecipients(pool, {
          maThongBao,
          doiTuongNhan,
          loaiThongBao,
          maLopHanhChinh,
          maHocKy,
          chiGuiNguoiCanhBao,
        });

        const recipientsRes = await pool
          .request()
          .input('MaThongBao', sql.Int, maThongBao)
          .query(`
            SELECT DISTINCT MaNguoiNhan, MaSinhVien
            FROM dbo.PhanHoiThongBao
            WHERE MaThongBao = @MaThongBao
          `);

        const recipientCodes = [];
        for (const row of recipientsRes.recordset || []) {
          if (row.MaNguoiNhan) {
            recipientCodes.push(String(row.MaNguoiNhan).trim());
          }
          if (row.MaSinhVien) {
            recipientCodes.push(String(row.MaSinhVien).trim());
          }
        }

        if (typeof dispatchAcademicNotification === 'function') {
          await dispatchAcademicNotification({
            recipientCodes,
            notification: {
              id: `notice_${maThongBao}`,
              type: 'pdt_notice',
              senderRole: 'PDT',
              maLopHanhChinh,
              maHocKy,
              title: tieuDe,
              body: rawNoiDung,
            },
          });
        }
      }

      return res.status(201).json({
        success: true,
        maThongBao,
        message: 'Đã đăng thông báo thành công.',
      });
    } catch (error) {
      console.error('Lỗi tạo thông báo PDT:', error);
      return res.status(500).json({
        success: false,
        message: 'Lỗi hệ thống khi tạo thông báo.',
      });
    }
  };

  deleteByPhongDaoTao = async (req, res) => {
    try {
      const maThongBao = Number(req.params.id);
      if (!maThongBao) {
        return res.status(400).json({
          success: false,
          message: 'Mã thông báo không hợp lệ.',
        });
      }

      const pool = await getPool();
      await pool
        .request()
        .input('MaThongBao', sql.Int, maThongBao)
        .query(`
          DELETE FROM dbo.PhanHoiThongBao WHERE MaThongBao = @MaThongBao;
          DELETE FROM dbo.ThongBaoChinhThuc WHERE MaThongBao = @MaThongBao;
        `);

      return res.status(200).json({
        success: true,
        message: 'Đã xóa thông báo.',
      });
    } catch (error) {
      console.error('Lỗi xóa thông báo PDT:', error);
      return res.status(500).json({
        success: false,
        message: 'Lỗi hệ thống khi xóa thông báo.',
      });
    }
  };

  getForSinhVien = async (req, res) => {
    try {
      const mssv = (req.params.mssv || '').trim();
      if (!mssv) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu mã sinh viên.',
        });
      }

      const pool = await getPool();
      const svRes = await pool
        .request()
        .input('MaSinhVien', sql.VarChar(20), mssv)
        .query(`
          SELECT TOP 1
            sv.MaSinhVien,
            sv.MaNguoiDung,
            sv.MaLopHanhChinh,
            cv.MaNguoiDung AS MaCoVanHocTap,
            cv.HoTen AS TenCoVanHocTap,
            cv.Email AS EmailCoVanHocTap,
            cv.SoDienThoai AS SdtCoVanHocTap
          FROM dbo.SinhVien sv
          LEFT JOIN dbo.LopHanhChinh lhc ON lhc.MaLopHanhChinh = sv.MaLopHanhChinh
          LEFT JOIN dbo.NguoiDung cv ON cv.MaNguoiDung = lhc.MaCoVanHocTap
          WHERE sv.MaSinhVien = @MaSinhVien OR sv.MaNguoiDung = @MaSinhVien
        `);

      const sv = svRes.recordset?.[0];
      if (!sv) {
        return res.status(404).json({
          success: false,
          message: 'Không tìm thấy sinh viên.',
        });
      }

      const [noticesRes, schedRes, attRes] = await Promise.all([
        pool
          .request()
          .input('MaSinhVien', sql.VarChar(20), sv.MaSinhVien)
          .input('MaNguoiDung', sql.VarChar(30), sv.MaNguoiDung)
          .input('MaLopHanhChinh', sql.VarChar(30), sv.MaLopHanhChinh)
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
              phtb.NoiDungPhanHoi,
              phtb.NgayPhanHoi
            FROM dbo.ThongBaoChinhThuc tb
            LEFT JOIN dbo.NguoiDung nd ON nd.MaNguoiDung = tb.MaNguoiDang
            LEFT JOIN dbo.PhanHoiThongBao phtb
              ON phtb.MaThongBao = tb.MaThongBao
             AND (
               phtb.MaNguoiNhan = @MaNguoiDung
               OR phtb.MaNguoiNhan = @MaSinhVien
               OR phtb.MaSinhVien = @MaSinhVien
             )
            WHERE tb.DoiTuongNhan IN ('TatCa', 'SinhVien')
              AND (
                tb.MaLopHanhChinh IS NULL
                OR LTRIM(RTRIM(tb.MaLopHanhChinh)) = ''
                OR @MaLopHanhChinh IS NULL
                OR tb.MaLopHanhChinh = @MaLopHanhChinh
                OR EXISTS (
                  SELECT 1 FROM dbo.PhanHoiThongBao x
                  WHERE x.MaThongBao = tb.MaThongBao
                    AND (
                      x.MaNguoiNhan = @MaNguoiDung
                      OR x.MaNguoiNhan = @MaSinhVien
                      OR x.MaSinhVien = @MaSinhVien
                    )
                )
              )
            ORDER BY tb.NgayDang DESC, tb.MaThongBao DESC
          `),
        pool
          .request()
          .input('MaSinhVien', sql.VarChar(20), sv.MaSinhVien)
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
          `),
        pool
          .request()
          .input('MaSinhVien', sql.VarChar(20), sv.MaSinhVien)
          .query(`
            WITH ThongKeBuoiHoc AS (
              SELECT MaLopHocPhan, COUNT(DISTINCT MaBuoiHoc) AS TongSoBuoi
              FROM dbo.BuoiHoc
              GROUP BY MaLopHocPhan
            )
            SELECT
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
              lhp.MaLopHocPhan, lhp.MaHocKy, hk.TenHocKy, mh.MaMonHoc,
              mh.TenMonHoc, mh.SoTinChi, lhp.TenNhom, tbh.TongSoBuoi
            ORDER BY lhp.MaHocKy DESC, mh.MaMonHoc ASC
          `),
      ]);

      const rows = schedRes.recordset || [];
      const schedule = rows.map((r) => ({
        MaLopHocPhan: r.MaLopHocPhan,
        MaHocKy: r.MaHocKy,
        TenHocKy: r.TenHocKy,
        MaMonHoc: r.MaMonHoc,
        TenMonHoc: r.TenMonHoc,
        SoTinChi: r.SoTinChi,
        TenNhom: r.TenNhom,
        PhongHoc: r.PhongHoc,
        ThuTrongTuan: r.ThuTrongTuan,
        TietBatDau: r.TietBatDau,
        SoTiet: r.SoTiet,
        LichHoc: r.LichHoc,
      }));

      const lecturers = rows
        .filter((r) => r.TenGiangVien || r.MaGiangVien)
        .map((r) => ({
          MaHocKy: r.MaHocKy,
          MaGiangVien: r.MaGiangVien,
          HoTen: r.TenGiangVien || 'Chưa phân công',
          Email: r.EmailGiangVien || '-',
          SoDienThoai: r.SdtGiangVien || '-',
          MaMonHoc: r.MaMonHoc,
          TenMonHoc: r.TenMonHoc,
          TenNhom: r.TenNhom,
          LichHoc: r.LichHoc,
        }));

      const advisor = sv.TenCoVanHocTap
        ? {
            MaCoVanHocTap: sv.MaCoVanHocTap,
            HoTen: sv.TenCoVanHocTap,
            Email: sv.EmailCoVanHocTap || '-',
            SoDienThoai: sv.SdtCoVanHocTap || '-',
          }
        : null;

      const allAtt = attRes.recordset || [];

      const notices = (noticesRes.recordset || []).map((n) => {
        const { maHocKy, cleanContent } = extractSemesterTag(n.NoiDung);
        const type = normalizeNoticeType(n.LoaiThongBao);
        const semAtt = filterBySemester(allAtt, maHocKy);

        return {
          ...n,
          NoiDung: cleanContent,
          MaHocKy: maHocKy,
          LoaiThongBao: type,
          DaDoc: Boolean(n.DaDoc),
          thoiKhoaBieu:
            type === 'ThoiKhoaBieu' ? filterBySemester(schedule, maHocKy) : [],
          danhSachGiangVien:
            type === 'GiangVienCvht'
              ? filterBySemester(lecturers, maHocKy)
              : [],
          coVanHocTap: type === 'GiangVienCvht' ? advisor : null,
          diemDanh: type === 'DiemDanhCamThi' ? semAtt : [],
          monCamThi:
            type === 'DiemDanhCamThi'
              ? semAtt.filter((x) => x.TrangThaiChuyenCan === 'CamThi')
              : [],
          canhBaoNghiNhieu:
            type === 'DiemDanhCamThi'
              ? semAtt.filter((x) => x.TrangThaiChuyenCan !== 'BinhThuong')
              : [],
        };
      });

      return res.status(200).json({
        success: true,
        notices,
      });
    } catch (error) {
      console.error('Lỗi lấy thông báo sinh viên:', error);
      return res.status(500).json({
        success: false,
        message: 'Lỗi hệ thống khi tải thông báo sinh viên.',
      });
    }
  };

  replyBySinhVien = async (req, res) => {
    try {
      const maThongBao = Number(req.params.id);
      const mssv = (req.params.mssv || '').trim();
      const noiDungPhanHoi = (
        req.body.NoiDungPhanHoi ||
        req.body.noiDungPhanHoi ||
        ''
      ).trim();

      if (!maThongBao || !mssv) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu thông tin thông báo hoặc mã sinh viên.',
        });
      }

      const pool = await getPool();
      const svRes = await pool
        .request()
        .input('MaSinhVien', sql.VarChar(20), mssv)
        .query(`
          SELECT TOP 1 MaSinhVien, MaNguoiDung
          FROM dbo.SinhVien
          WHERE MaSinhVien = @MaSinhVien OR MaNguoiDung = @MaSinhVien
        `);

      const sv = svRes.recordset?.[0];
      if (!sv) {
        return res.status(404).json({
          success: false,
          message: 'Không tìm thấy sinh viên.',
        });
      }

      await pool
        .request()
        .input('MaThongBao', sql.Int, maThongBao)
        .input('MaNguoiNhan', sql.VarChar(30), sv.MaNguoiDung)
        .input('MaSinhVien', sql.VarChar(20), sv.MaSinhVien)
        .input('NoiDungPhanHoi', sql.NVarChar(sql.MAX), noiDungPhanHoi || null)
        .query(`
          MERGE dbo.PhanHoiThongBao AS target
          USING (SELECT @MaThongBao AS MaThongBao, @MaNguoiNhan AS MaNguoiNhan) AS src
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
              @MaThongBao, @MaNguoiNhan, 'SinhVien', @MaSinhVien, 1, SYSDATETIME(),
              @NoiDungPhanHoi, CASE WHEN @NoiDungPhanHoi IS NOT NULL AND LEN(@NoiDungPhanHoi) > 0 THEN SYSDATETIME() ELSE NULL END
            );
        `);

      return res.status(200).json({
        success: true,
        message: 'Đã xác nhận thông báo.',
      });
    } catch (error) {
      console.error('Lỗi sinh viên phản hồi thông báo:', error);
      return res.status(500).json({
        success: false,
        message: 'Không thể lưu phản hồi thông báo.',
      });
    }
  };
}

module.exports = new ThongBaoController();
