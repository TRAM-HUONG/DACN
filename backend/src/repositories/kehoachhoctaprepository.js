const sql = require('mssql/msnodesqlv8');
const db = require('../config/db');
const { emitToUser } = require('../realtime/socket');
const { sendPushToUsers } = require('../realtime/fcm');

async function getPool() {
  if (db && typeof db.then === 'function') return await db;
  if (db?.poolPromise) return await db.poolPromise;
  if (typeof db?.getPool === 'function') return await db.getPool();
  return await db;
}

function parseMoTaMeta(rawMoTa) {
  if (!rawMoTa) return {};
  try {
    const parsed = JSON.parse(rawMoTa);
    if (parsed && typeof parsed === 'object' && parsed.__khMeta) {
      return parsed;
    }
  } catch (_) {}
  return { ghiChu: rawMoTa };
}

function buildMoTaMeta(item) {
  return JSON.stringify({
    __khMeta: true,
    loai: item.loai || 'baoCao',
    maMonHoc: item.maMonHoc || '',
    tenMonHoc: item.tenMonHoc || '',
    maLopHocPhan: item.maLopHocPhan || null,
    maHocKy: item.maHocKy || null,
    ghiChu: item.ghiChu || null,
    lanThongBaoCuoi: item.lanThongBaoCuoi || null,
    daThongBao: Boolean(item.daThongBao),
    daCanhBaoQuaHan: Boolean(item.daCanhBaoQuaHan),
  });
}

function getChuKyNhac(thoiGianHen, now) {
  const conLai = thoiGianHen.getTime() - now.getTime();
  if (conLai < 0) return null;
  if (conLai <= 60 * 60 * 1000) return 5 * 60 * 1000;
  if (conLai <= 24 * 60 * 60 * 1000) return 30 * 60 * 1000;
  return 3 * 24 * 60 * 60 * 1000;
}

function canNhacNgayBayGio(row, meta, now) {
  if (row.DaHoanThanh) return false;
  const hen = new Date(row.ThoiGianHen);
  if (isNaN(hen.getTime())) return false;

  const isQuaHan = now.getTime() > hen.getTime();
  if (isQuaHan) return !meta.daCanhBaoQuaHan;

  const chuKy = getChuKyNhac(hen, now);
  if (!chuKy) return false;

  const last = meta.lanThongBaoCuoi ? new Date(meta.lanThongBaoCuoi) : null;
  if (!last || isNaN(last.getTime())) {
    return hen.getTime() - now.getTime() <= 24 * 60 * 60 * 1000;
  }
  return now.getTime() - last.getTime() >= chuKy;
}

class KeHoachHocTapRepository {
  async resolveMaSinhVien(userCode) {
    const row = await this.resolveSinhVienVaNguoiDung(userCode);
    return row ? row.MaSinhVien : null;
  }

  async resolveSinhVienVaNguoiDung(userCode) {
    const pool = await getPool();
    const res = await pool
      .request()
      .input('UserCode', sql.VarChar(50), String(userCode).trim())
      .query(`
        SELECT TOP 1
          sv.MaSinhVien,
          sv.MaNguoiDung,
          sv.MaLopHanhChinh
        FROM dbo.SinhVien sv
        LEFT JOIN dbo.NguoiDung nd ON nd.MaNguoiDung = sv.MaNguoiDung
        WHERE sv.MaSinhVien = @UserCode
           OR sv.MaNguoiDung = @UserCode
           OR nd.TenDangNhap = @UserCode
      `);
    return res.recordset[0] || null;
  }

  async getKeHoachBySinhVien(maSinhVien) {
    const pool = await getPool();
    const svInfo = await this.resolveSinhVienVaNguoiDung(maSinhVien);
    if (!svInfo?.MaNguoiDung) return [];

    const res = await pool
      .request()
      .input('MaNguoiDung', sql.VarChar(30), svInfo.MaNguoiDung)
      .query(`
        SELECT
          MaNhacHen,
          MaNguoiDung,
          TieuDe,
          MoTa,
          ThoiGianHen,
          DaHoanThanh,
          NgayTao
        FROM dbo.LichNhacHen
        WHERE MaNguoiDung = @MaNguoiDung
        ORDER BY ThoiGianHen DESC, MaNhacHen DESC
      `);

    return (res.recordset || []).map((row) => {
      const meta = parseMoTaMeta(row.MoTa);
      return {
        id: String(row.MaNhacHen),
        maNhacHen: row.MaNhacHen,
        loai: meta.loai || 'baoCao',
        maMonHoc: meta.maMonHoc || '',
        tenMonHoc: meta.tenMonHoc || '',
        maLopHocPhan: meta.maLopHocPhan || null,
        maHocKy: meta.maHocKy || null,
        tieuDe: row.TieuDe || '',
        ghiChu: meta.ghiChu || null,
        thoiGianNhac: row.ThoiGianHen
          ? new Date(row.ThoiGianHen).toISOString()
          : new Date().toISOString(),
        lanThongBaoCuoi: meta.lanThongBaoCuoi || null,
        daThongBao: Boolean(meta.daThongBao),
        daCanhBaoQuaHan: Boolean(meta.daCanhBaoQuaHan),
        daHoanThanh: Boolean(row.DaHoanThanh),
      };
    });
  }

  async getMonChuaHoacDangHoc(maSinhVien) {
    const pool = await getPool();
    const res = await pool
      .request()
      .input('MaSinhVien', sql.VarChar(20), maSinhVien)
      .query(`
        WITH SvInfo AS (
          SELECT TOP 1
            sv.MaSinhVien,
            sv.MaLopHanhChinh,
            lhc.MaNganh
          FROM dbo.SinhVien sv
          LEFT JOIN dbo.LopHanhChinh lhc
            ON lhc.MaLopHanhChinh = sv.MaLopHanhChinh
          WHERE sv.MaSinhVien = @MaSinhVien
        ),
        MonDaCoDiem AS (
          SELECT DISTINCT lhp.MaMonHoc
          FROM dbo.KetQuaHocTap kq
          INNER JOIN dbo.LopHocPhan lhp
            ON lhp.MaLopHocPhan = kq.MaLopHocPhan
          WHERE kq.MaSinhVien = @MaSinhVien
            AND (
              kq.DiemTongKet IS NOT NULL
              OR kq.TrangThaiMon IN (N'Dat', N'RotMon', N'HoanThanh')
            )
        ),
        MonDangHocChuaCoDiem AS (
          SELECT
            lhp.MaMonHoc,
            mh.TenMonHoc,
            lhp.MaLopHocPhan,
            lhp.MaHocKy,
            N'Đang học (chưa có điểm)' AS TrangThai
          FROM SvInfo sv
          INNER JOIN dbo.LopHocPhan lhp
            ON (sv.MaLopHanhChinh IS NOT NULL AND lhp.MaLopHanhChinh = sv.MaLopHanhChinh)
            OR EXISTS (
              SELECT 1
              FROM dbo.KetQuaHocTap kq
              WHERE kq.MaSinhVien = sv.MaSinhVien
                AND kq.MaLopHocPhan = lhp.MaLopHocPhan
            )
          INNER JOIN dbo.MonHoc mh
            ON mh.MaMonHoc = lhp.MaMonHoc
          WHERE lhp.MaMonHoc NOT IN (SELECT MaMonHoc FROM MonDaCoDiem)
        ),
        MonChuaHocKhung AS (
          SELECT
            ctk.MaMonHoc,
            mh.TenMonHoc,
            CAST(NULL AS VARCHAR(30)) AS MaLopHocPhan,
            CAST(ctk.HocKyDuKien AS VARCHAR(20)) AS MaHocKy,
            N'Chưa học' AS TrangThai
          FROM SvInfo sv
          INNER JOIN dbo.ChuongTrinhKhung ctk
            ON ctk.MaNganh = sv.MaNganh
          INNER JOIN dbo.MonHoc mh
            ON mh.MaMonHoc = ctk.MaMonHoc
          WHERE ctk.MaMonHoc NOT IN (SELECT MaMonHoc FROM MonDaCoDiem)
            AND ctk.MaMonHoc NOT IN (SELECT MaMonHoc FROM MonDangHocChuaCoDiem)
        )
        SELECT
          MaMonHoc,
          TenMonHoc,
          MaLopHocPhan,
          MaHocKy,
          TrangThai
        FROM MonDangHocChuaCoDiem
        UNION ALL
        SELECT
          MaMonHoc,
          TenMonHoc,
          MaLopHocPhan,
          MaHocKy,
          TrangThai
        FROM MonChuaHocKhung
        ORDER BY MaMonHoc ASC
      `);

    return (res.recordset || []).map((row, idx) => ({
      key: `${row.MaMonHoc}_${row.MaLopHocPhan || 'CTK'}_${idx}`,
      maMonHoc: row.MaMonHoc,
      tenMonHoc: row.TenMonHoc,
      maLopHocPhan: row.MaLopHocPhan,
      maHocKy: row.MaHocKy,
      trangThai: row.TrangThai,
    }));
  }

  async saveKeHoachBySinhVien(maSinhVien, items) {
    const pool = await getPool();
    const svInfo = await this.resolveSinhVienVaNguoiDung(maSinhVien);
    if (!svInfo?.MaNguoiDung) return [];

    const tx = new sql.Transaction(pool);
    await tx.begin();
    try {
      await new sql.Request(tx)
        .input('MaNguoiDung', sql.VarChar(30), svInfo.MaNguoiDung)
        .query(`
          DELETE FROM dbo.LichNhacHen
          WHERE MaNguoiDung = @MaNguoiDung
        `);

      for (const item of items || []) {
        const dt = item.thoiGianNhac ? new Date(item.thoiGianNhac) : new Date();
        await new sql.Request(tx)
          .input('MaNguoiDung', sql.VarChar(30), svInfo.MaNguoiDung)
          .input('TieuDe', sql.NVarChar(200), (item.tieuDe || '').toString().trim())
          .input('MoTa', sql.NVarChar(500), buildMoTaMeta(item))
          .input('ThoiGianHen', sql.DateTime2, isNaN(dt.getTime()) ? new Date() : dt)
          .input('DaHoanThanh', sql.Bit, item.daHoanThanh ? 1 : 0)
          .query(`
            INSERT INTO dbo.LichNhacHen (
              MaNguoiDung,
              TieuDe,
              MoTa,
              ThoiGianHen,
              DaHoanThanh
            )
            VALUES (
              @MaNguoiDung,
              @TieuDe,
              @MoTa,
              @ThoiGianHen,
              @DaHoanThanh
            );
          `);
      }

      await tx.commit();
      return await this.getKeHoachBySinhVien(svInfo.MaSinhVien);
    } catch (err) {
      await tx.rollback();
      throw err;
    }
  }

  async taoThongBaoNhacHen({
    maSinhVien,
    maNguoiNhan,
    tieuDe,
    noiDung,
  }) {
    const pool = await getPool();
    const svInfo = await this.resolveSinhVienVaNguoiDung(maSinhVien);
    const nguoiDang = svInfo?.MaNguoiDung || maNguoiNhan;

    const tbRes = await pool
      .request()
      .input('TieuDe', sql.NVarChar(200), tieuDe.slice(0, 200))
      .input('NoiDung', sql.NVarChar(sql.MAX), noiDung)
      .input('MaLopHanhChinh', sql.VarChar(30), svInfo?.MaLopHanhChinh || null)
      .input('MaNguoiDang', sql.VarChar(30), nguoiDang)
      .query(`
        INSERT INTO dbo.ThongBaoChinhThuc (
          TieuDe,
          NoiDung,
          LoaiThongBao,
          DoiTuongNhan,
          MaLopHanhChinh,
          MaNguoiDang
        )
        OUTPUT INSERTED.MaThongBao, INSERTED.TieuDe, INSERTED.NoiDung
        VALUES (
          @TieuDe,
          @NoiDung,
          'HocVu',
          'SinhVien',
          @MaLopHanhChinh,
          @MaNguoiDang
        );
      `);

    const createdTb = tbRes.recordset[0];
    if (createdTb?.MaThongBao && maNguoiNhan) {
      await pool
        .request()
        .input('MaThongBao', sql.Int, createdTb.MaThongBao)
        .input('MaNguoiNhan', sql.VarChar(30), maNguoiNhan)
        .input('MaSinhVien', sql.VarChar(20), svInfo?.MaSinhVien || null)
        .query(`
          IF NOT EXISTS (
            SELECT 1
            FROM dbo.PhanHoiThongBao
            WHERE MaThongBao = @MaThongBao AND MaNguoiNhan = @MaNguoiNhan
          )
          BEGIN
            INSERT INTO dbo.PhanHoiThongBao (
              MaThongBao,
              MaNguoiNhan,
              VaiTroNguoiGui,
              MaSinhVien,
              DaDoc
            )
            VALUES (
              @MaThongBao,
              @MaNguoiNhan,
              'SinhVien',
              @MaSinhVien,
              0
            );
          END
        `);
    }

    const payload = {
      maThongBao: createdTb?.MaThongBao || null,
      maSinhVien: svInfo?.MaSinhVien || maSinhVien,
      maNguoiNhan,
      tieuDe,
      noiDung,
      thoiGian: new Date().toISOString(),
    };

    emitToUser(
      [maNguoiNhan, svInfo?.MaSinhVien, maSinhVien],
      'ke-hoach:nhac-hen',
      payload
    );

    return createdTb || payload;
  }

  async quetKeHoachDinhKy() {
    const pool = await getPool();
    const now = new Date();

    const rowsRes = await pool.request().query(`
      SELECT
        lnh.MaNhacHen,
        lnh.MaNguoiDung,
        lnh.TieuDe,
        lnh.MoTa,
        lnh.ThoiGianHen,
        lnh.DaHoanThanh,
        sv.MaSinhVien,
        sv.MaLopHanhChinh,
        nd.TenDangNhap
      FROM dbo.LichNhacHen lnh
      LEFT JOIN dbo.SinhVien sv ON sv.MaNguoiDung = lnh.MaNguoiDung
      LEFT JOIN dbo.NguoiDung nd ON nd.MaNguoiDung = lnh.MaNguoiDung
      WHERE lnh.DaHoanThanh = 0
    `);

    for (const row of rowsRes.recordset || []) {
      const meta = parseMoTaMeta(row.MoTa);
      if (!canNhacNgayBayGio(row, meta, now)) continue;

      const hen = new Date(row.ThoiGianHen);
      const isQuaHan = now.getTime() > hen.getTime();
      const tenMon = meta.tenMonHoc || meta.maMonHoc || 'Môn học';
      const tieuDe = isQuaHan
        ? `Bài của bạn đã quá hạn: ${tenMon} - ${row.TieuDe || 'Kế hoạch học tập'}`
        : `Nhắc lịch ${tenMon}: ${row.TieuDe || 'Kế hoạch học tập'}`;
      const noiDung = `${isQuaHan ? 'Đã quá hạn' : 'Mốc'} ${hen.toLocaleString('vi-VN')} (${tenMon}). ${meta.ghiChu || ''}`.trim();

      if (isQuaHan) {
        await this.taoThongBaoNhacHen({
          maSinhVien: row.MaSinhVien || row.MaNguoiDung,
          maNguoiNhan: row.MaNguoiDung,
          maLopHocPhan: meta.maLopHocPhan || null,
          tieuDe,
          noiDung,
        });
      }

      const targetUsers = [row.MaNguoiDung, row.MaSinhVien, row.TenDangNhap];
      const payload = {
        maSinhVien: row.MaSinhVien || null,
        maNguoiNhan: row.MaNguoiDung,
        tieuDe,
        noiDung,
        quaHan: isQuaHan,
        thoiGian: now.toISOString(),
      };

      emitToUser(targetUsers, 'ke-hoach:nhac-hen', payload);
      await sendPushToUsers(targetUsers, {
        title: isQuaHan ? 'Bài của bạn đã quá hạn' : 'Nhắc lịch học tập',
        body: `${tenMon} - ${row.TieuDe || ''}`.trim(),
        data: payload,
      });

      const nextMeta = {
        ...meta,
        lanThongBaoCuoi: now.toISOString(),
        daThongBao: true,
        daCanhBaoQuaHan: isQuaHan ? true : Boolean(meta.daCanhBaoQuaHan),
      };

      await pool
        .request()
        .input('MaNhacHen', sql.Int, row.MaNhacHen)
        .input('MoTa', sql.NVarChar(500), buildMoTaMeta(nextMeta))
        .query(`
          UPDATE dbo.LichNhacHen
          SET MoTa = @MoTa
          WHERE MaNhacHen = @MaNhacHen
        `);
    }
  }
}

module.exports = new KeHoachHocTapRepository();
