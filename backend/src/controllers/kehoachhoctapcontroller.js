const repo = require('../repositories/kehoachhoctaprepository');
const { emitToUser } = require('../realtime/socket');
const { registerFcmToken } = require('../realtime/fcm');

function extractUserCode(req) {
  return (
    req.query.userCode ||
    req.body?.userCode ||
    req.headers['x-user-code'] ||
    ''
  )
    .toString()
    .trim();
}

class KeHoachHocTapController {
  async getKeHoach(req, res, next) {
    try {
      const userCode = extractUserCode(req);
      if (!userCode) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu thông tin userCode của sinh viên.',
        });
      }

      const maSinhVien = await repo.resolveMaSinhVien(userCode);
      if (!maSinhVien) {
        return res.status(404).json({
          success: false,
          message: 'Không tìm thấy sinh viên tương ứng.',
        });
      }

      const [items, monHoc] = await Promise.all([
        repo.getKeHoachBySinhVien(maSinhVien),
        repo.getMonChuaHoacDangHoc(maSinhVien),
      ]);

      return res.json({
        success: true,
        maSinhVien,
        data: items,
        monHoc,
      });
    } catch (err) {
      return next(err);
    }
  }

  async saveKeHoach(req, res, next) {
    try {
      const userCode = extractUserCode(req);
      if (!userCode) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu thông tin userCode của sinh viên.',
        });
      }

      const maSinhVien = await repo.resolveMaSinhVien(userCode);
      if (!maSinhVien) {
        return res.status(404).json({
          success: false,
          message: 'Không tìm thấy sinh viên tương ứng.',
        });
      }

      const items = Array.isArray(req.body?.items) ? req.body.items : [];
      const saved = await repo.saveKeHoachBySinhVien(maSinhVien, items);
      return res.json({
        success: true,
        message: 'Đã lưu kế hoạch học tập.',
        data: saved,
      });
    } catch (err) {
      return next(err);
    }
  }

  async guiThongBaoNhacHen(req, res, next) {
    try {
      const userCode = extractUserCode(req);
      const tieuDe = (req.body?.tieuDe || '').toString().trim();
      const noiDung = (req.body?.noiDung || '').toString().trim();
      const maLopHocPhan = req.body?.maLopHocPhan
        ? req.body.maLopHocPhan.toString().trim()
        : null;
      const luuDb = req.body?.luuDb === true;

      if (!userCode || !tieuDe || !noiDung) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu userCode, tieuDe hoặc noiDung thông báo.',
        });
      }

      const resolved = await repo.resolveSinhVienVaNguoiDung(userCode);
      if (!resolved) {
        return res.status(404).json({
          success: false,
          message: 'Không tìm thấy sinh viên để gửi thông báo.',
        });
      }

      const maNguoiNhan = resolved.MaNguoiDung || resolved.MaSinhVien;

      if (luuDb) {
        const created = await repo.taoThongBaoNhacHen({
          maSinhVien: resolved.MaSinhVien,
          maNguoiNhan,
          maLopHocPhan,
          tieuDe,
          noiDung,
        });

        return res.status(201).json({
          success: true,
          savedToDb: true,
          message: 'Đã lưu cảnh báo quá hạn và gửi thông báo.',
          data: created,
        });
      }

      const payload = {
        maSinhVien: resolved.MaSinhVien,
        maNguoiNhan,
        tieuDe,
        noiDung,
        quaHan: false,
        thoiGian: new Date().toISOString(),
      };

      emitToUser(
        [maNguoiNhan, resolved.MaSinhVien, userCode],
        'ke-hoach:nhac-hen',
        payload
      );

      return res.json({
        success: true,
        savedToDb: false,
        message: 'Đã đẩy nhắc hẹn realtime (không lưu DB).',
        data: payload,
      });
    } catch (err) {
      return next(err);
    }
  }

  async dangKyFcmToken(req, res, next) {
    try {
      const userCode = extractUserCode(req);
      const token = (req.body?.token || '').toString().trim();

      if (!userCode || !token) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu userCode hoặc fcm token.',
        });
      }

      const resolved = await repo.resolveSinhVienVaNguoiDung(userCode);
      registerFcmToken(
        [userCode, resolved?.MaSinhVien, resolved?.MaNguoiDung],
        token
      );

      return res.json({
        success: true,
        message: 'Đã đăng ký FCM token thành công.',
      });
    } catch (err) {
      return next(err);
    }
  }
}

module.exports = new KeHoachHocTapController();