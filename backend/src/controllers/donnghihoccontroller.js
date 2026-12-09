const fs = require('fs');
const path = require('path');
const multer = require('multer');
const repo = require('../repositories/donnghihocrepository');

const DATE_REGEX = /^\d{4}-\d{2}-\d{2}$/;
const uploadDir = path.join(__dirname, '../../uploads/minh-chung');
fs.mkdirSync(uploadDir, { recursive: true });

const ALLOWED_EXTENSIONS = new Set([
  '.png',
  '.jpg',
  '.jpeg',
  '.webp',
  '.pdf',
  '.doc',
  '.docx',
]);

const storage = multer.diskStorage({
  destination: (req, file, cb) => cb(null, uploadDir),
  filename: (req, file, cb) => {
    const ext = path.extname(file.originalname || '').toLowerCase();
    const safeExt = ALLOWED_EXTENSIONS.has(ext) ? ext : '.bin';
    const baseName = path
      .basename(file.originalname || 'minh_chung', ext)
      .replace(/[^a-zA-Z0-9_-]/g, '_')
      .slice(0, 40);
    const uniqueSuffix = `${Date.now()}_${Math.round(Math.random() * 1e6)}`;
    cb(null, `${baseName || 'minh_chung'}_${uniqueSuffix}${safeExt}`);
  },
});

const uploadMinhChung = multer({
  storage,
  limits: { fileSize: 10 * 1024 * 1024 },
  fileFilter: (req, file, cb) => {
    const ext = path.extname(file.originalname || '').toLowerCase();
    if (!ALLOWED_EXTENSIONS.has(ext)) {
      return cb(
        new Error(
          'Chỉ chấp nhận tệp ảnh (.png, .jpg, .jpeg, .webp) hoặc tài liệu (.pdf, .doc, .docx)'
        )
      );
    }
    cb(null, true);
  },
}).single('minhChung');

function removeUploadedFile(file) {
  if (!file || !file.path) return;
  fs.unlink(file.path, () => {});
}

function removeUploadedFileByUrl(minhChungUrl) {
  if (!minhChungUrl) return;
  const fileName = path.basename(String(minhChungUrl));
  if (!fileName || fileName === '.' || fileName === '..') return;
  const fullPath = path.join(uploadDir, fileName);
  fs.unlink(fullPath, () => {});
}

async function listDonNghiHoc(req, res) {
  try {
    const rawCode =
      req.query.maSinhVien || req.query.userCode || req.headers['x-user-code'];
    const maSinhVien = await repo.resolveMaSinhVien({
      maSinhVien: req.query.maSinhVien,
      userCode: rawCode,
    });

    if (!maSinhVien) {
      return res.status(400).json({
        success: false,
        message: 'Không xác định được mã sinh viên hợp lệ',
      });
    }

    const [donList, lopHocPhanList] = await Promise.all([
      repo.getDonBySinhVien(maSinhVien),
      repo.getLopHocPhanCuaSinhVien(maSinhVien),
    ]);

    return res.json({
      success: true,
      data: donList,
      lopHocPhan: lopHocPhanList,
    });
  } catch (err) {
    console.error('Lỗi lấy danh sách đơn nghỉ học:', err);
    return res.status(500).json({
      success: false,
      message: 'Lỗi máy chủ khi tải danh sách đơn nghỉ học',
    });
  }
}

async function taoDonNghiHoc(req, res) {
  try {
    const rawMaSinhVien = (req.body.maSinhVien || '').trim();
    const rawUserCode = (
      req.body.userCode ||
      req.headers['x-user-code'] ||
      ''
    ).trim();
    const maLopHocPhan = (req.body.maLopHocPhan || '').trim() || null;
    const tuNgay = (req.body.tuNgay || '').trim();
    const denNgay = (req.body.denNgay || '').trim();
    const lyDo = (req.body.lyDo || '').trim();

    const maSinhVien = await repo.resolveMaSinhVien({
      maSinhVien: rawMaSinhVien || null,
      userCode: rawUserCode || null,
    });

    if (!maSinhVien) {
      removeUploadedFile(req.file);
      return res.status(400).json({
        success: false,
        message: 'Thiếu hoặc không tìm thấy mã sinh viên',
      });
    }

    if (!DATE_REGEX.test(tuNgay) || !DATE_REGEX.test(denNgay)) {
      removeUploadedFile(req.file);
      return res.status(400).json({
        success: false,
        message:
          'Ngày bắt đầu và ngày kết thúc phải theo định dạng YYYY-MM-DD',
      });
    }

    if (denNgay < tuNgay) {
      removeUploadedFile(req.file);
      return res.status(400).json({
        success: false,
        message: 'Đến ngày không được nhỏ hơn Từ ngày',
      });
    }

    if (!lyDo || lyDo.length < 3) {
      removeUploadedFile(req.file);
      return res.status(400).json({
        success: false,
        message: 'Vui lòng nhập lý do xin nghỉ phép (tối thiểu 3 ký tự)',
      });
    }

    if (lyDo.length > 500) {
      removeUploadedFile(req.file);
      return res.status(400).json({
        success: false,
        message: 'Lý do xin nghỉ phép tối đa 500 ký tự',
      });
    }

    const minhChungUrl = req.file
      ? `/files/minh-chung/${path.basename(req.file.path)}`
      : null;

    const created = await repo.createDonXinNghiHoc({
      maSinhVien,
      maLopHocPhan,
      tuNgay,
      denNgay,
      lyDo,
      minhChungUrl,
    });

    return res.status(201).json({
      success: true,
      message: 'Nộp đơn xin nghỉ phép thành công',
      data: created,
    });
  } catch (err) {
    removeUploadedFile(req.file);
    console.error('Lỗi tạo đơn xin nghỉ học:', err);
    return res.status(500).json({
      success: false,
      message: err.message || 'Lỗi máy chủ khi lưu đơn xin nghỉ phép',
    });
  }
}

async function xoaDonNghiHoc(req, res) {
  try {
    const maDon = Number(req.params.maDon);
    if (!Number.isInteger(maDon) || maDon <= 0) {
      return res.status(400).json({
        success: false,
        message: 'Mã đơn nghỉ học không hợp lệ',
      });
    }

    const rawCode =
      req.body?.maSinhVien ||
      req.body?.userCode ||
      req.query?.maSinhVien ||
      req.query?.userCode ||
      req.headers['x-user-code'];

    const maSinhVien = await repo.resolveMaSinhVien({
      maSinhVien: req.body?.maSinhVien || req.query?.maSinhVien,
      userCode: rawCode,
    });

    if (!maSinhVien) {
      return res.status(400).json({
        success: false,
        message: 'Không xác định được mã sinh viên hợp lệ',
      });
    }

    const existing = await repo.getDonByIdAndSinhVien(maDon, maSinhVien);
    if (!existing) {
      return res.status(404).json({
        success: false,
        message: 'Không tìm thấy đơn xin nghỉ phép của sinh viên này',
      });
    }

    if (existing.TrangThaiDuyet !== 'ChoDuyet') {
      return res.status(400).json({
        success: false,
        message:
          'Chỉ có thể xóa đơn đang ở trạng thái chờ duyệt (ChoDuyet)',
      });
    }

    const deleted = await repo.deleteDonById(maDon, maSinhVien);
    if (!deleted) {
      return res.status(409).json({
        success: false,
        message: 'Không thể xóa đơn do trạng thái đã thay đổi',
      });
    }

    removeUploadedFileByUrl(deleted.MinhChungUrl);

    return res.json({
      success: true,
      message: 'Đã xóa đơn xin nghỉ phép thành công',
      data: deleted,
    });
  } catch (err) {
    console.error('Lỗi xóa đơn xin nghỉ học:', err);
    return res.status(500).json({
      success: false,
      message: 'Lỗi máy chủ khi xóa đơn xin nghỉ phép',
    });
  }
}

async function listDonChoGiangVien(req, res) {
  try {
    const rawKey =
      req.params.maGiangVien ||
      req.query.maGiangVien ||
      req.query.userCode ||
      req.headers['x-user-code'];
    const maLopHocPhan = (req.query.maLopHocPhan || '').trim() || null;

    const lecturer = await repo.resolveMaGiangVien(rawKey);
    if (!lecturer) {
      return res.status(404).json({
        success: false,
        message: 'Không tìm thấy thông tin giảng viên',
      });
    }

    const donList = await repo.getDonChoGiangVien(
      lecturer.MaNguoiDung,
      maLopHocPhan
    );

    return res.json({
      success: true,
      maGiangVien: lecturer.MaNguoiDung,
      data: donList,
    });
  } catch (err) {
    console.error('Lỗi lấy đơn nghỉ học cho giảng viên:', err);
    return res.status(500).json({
      success: false,
      message: 'Lỗi máy chủ khi tải danh sách đơn xin nghỉ phép của lớp',
    });
  }
}

async function duyetDon(req, res) {
  try {
    const maDon = Number(req.params.maDon);
    if (!Number.isInteger(maDon) || maDon <= 0) {
      return res.status(400).json({
        success: false,
        message: 'Mã đơn nghỉ học không hợp lệ',
      });
    }

    const rawTrangThai = String(req.body?.trangThaiDuyet || '').trim();
    const allowedStatus = new Set(['DaDuyet', 'TuChoi', 'ChoDuyet']);
    if (!allowedStatus.has(rawTrangThai)) {
      return res.status(400).json({
        success: false,
        message:
          'Trạng thái duyệt không hợp lệ (chỉ nhận DaDuyet, TuChoi hoặc ChoDuyet)',
      });
    }

    const rawNguoiDuyet =
      req.body?.nguoiDuyet ||
      req.body?.maGiangVien ||
      req.body?.userCode ||
      req.headers['x-user-code'] ||
      null;
    const lecturer = rawNguoiDuyet
      ? await repo.resolveMaGiangVien(rawNguoiDuyet)
      : null;
    const nguoiDuyet = lecturer?.MaNguoiDung || rawNguoiDuyet;

    const ghiChuDuyet = (req.body?.ghiChuDuyet || '').toString().trim() || null;

    const updated = await repo.duyetDonNghiHoc({
      maDon,
      trangThaiDuyet: rawTrangThai,
      nguoiDuyet,
      ghiChuDuyet,
    });

    if (!updated) {
      return res.status(404).json({
        success: false,
        message: 'Không tìm thấy đơn xin nghỉ phép',
      });
    }

    return res.json({
      success: true,
      message:
        rawTrangThai === 'DaDuyet'
          ? 'Đã duyệt đơn xin nghỉ phép'
          : rawTrangThai === 'TuChoi'
            ? 'Đã từ chối đơn xin nghỉ phép'
            : 'Đã cập nhật trạng thái đơn',
      data: updated,
    });
  } catch (err) {
    console.error('Lỗi duyệt đơn xin nghỉ học:', err);
    return res.status(500).json({
      success: false,
      message: 'Lỗi máy chủ khi duyệt đơn xin nghỉ phép',
    });
  }
}

module.exports = {
  uploadMinhChung,
  listDonNghiHoc,
  listDonChoGiangVien,
  taoDonNghiHoc,
  xoaDonNghiHoc,
  duyetDon,
};