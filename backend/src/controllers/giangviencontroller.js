const XLSX = require('xlsx');
const repo = require('../repositories/giangvienrepository');

class GiangVienController {
  _parseExcelRows(fileBuffer) {
    const workbook = XLSX.read(fileBuffer, { type: 'buffer', cellDates: true });
    const firstSheetName = workbook.SheetNames?.[0];
    if (!firstSheetName) return [];
    const sheet = workbook.Sheets[firstSheetName];
    return XLSX.utils.sheet_to_json(sheet, { defval: '' });
  }

  _normalizeKey(obj, candidates) {
    const map = {};
    for (const key of Object.keys(obj || {})) {
      const clean = String(key || '')
        .trim()
        .toLowerCase()
        .normalize('NFD')
        .replace(/[\u0300-\u036f]/g, '')
        .replace(/[^a-z0-9]/g, '');
      map[clean] = obj[key];
    }
    for (const c of candidates) {
      const cleanC = String(c)
        .trim()
        .toLowerCase()
        .normalize('NFD')
        .replace(/[\u0300-\u036f]/g, '')
        .replace(/[^a-z0-9]/g, '');
      if (
        map[cleanC] !== undefined &&
        map[cleanC] !== null &&
        String(map[cleanC]).trim() !== ''
      ) {
        return map[cleanC];
      }
    }
    return null;
  }

  _mapAttendanceStatusFromExcel(rawVal) {
    const v = String(rawVal || '')
      .trim()
      .toLowerCase()
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .replace(/[^a-z0-9]/g, '');

    if (['comat', 'present', 'co', 'x', '1'].includes(v)) return 'CoMat';
    if (['ditre', 'late', 'tre', 'muon'].includes(v)) return 'DiTre';
    if (['vangcophep', 'cophep', 'p'].includes(v)) return 'VangCoPhep';
    if (['vangkhongphep', 'khongphep', 'kp', 'vang', 'absent', '0'].includes(v)) {
      return 'VangKhongPhep';
    }
    return 'CoMat';
  }

  _formatExcelDate(rawDate, fallbackDate) {
    if (!rawDate) return fallbackDate;
    if (rawDate instanceof Date && !Number.isNaN(rawDate.getTime())) {
      return rawDate.toISOString().slice(0, 10);
    }
    const str = String(rawDate).trim();
    if (/^\d{4}-\d{2}-\d{2}$/.test(str)) return str;
    const parsed = new Date(str);
    if (!Number.isNaN(parsed.getTime())) {
      return parsed.toISOString().slice(0, 10);
    }
    return fallbackDate;
  }

  async _resolveLecturer(req) {
    const rawKey = String(
      req.body?.maGiangVien ||
        req.body?.MaGiangVien ||
        req.query?.maGiangVien ||
        req.query?.MaGiangVien ||
        req.headers['x-user-code'] ||
        ''
    ).trim();
    if (!rawKey) return null;
    return await repo.findLecturerByKey(rawKey);
  }

  getCourses = async (req, res) => {
    try {
      const lecturer = await repo.findLecturerByKey(req.params.maGiangVien);
      if (!lecturer) {
        return res
          .status(404)
          .json({ success: false, message: 'Không tìm thấy giảng viên.' });
      }

      const courses = await repo.getCoursesByLecturer(lecturer.MaNguoiDung);
      return res.status(200).json({
        success: true,
        maGiangVien: lecturer.MaNguoiDung,
        tenGiangVien: lecturer.HoTen,
        courses,
      });
    } catch (err) {
      console.error('Lỗi lấy lớp học phần giảng viên:', err);
      return res.status(500).json({
        success: false,
        message: 'Lỗi hệ thống khi tải lớp học phần.',
      });
    }
  };

  getCourseDetail = async (req, res) => {
    try {
      const maLopHocPhan = String(req.params.maLopHocPhan || '').trim();
      const ngayHoc =
        String(req.query.ngayHoc || '').trim() ||
        new Date().toISOString().slice(0, 10);

      if (!maLopHocPhan) {
        return res
          .status(400)
          .json({ success: false, message: 'Thiếu mã lớp học phần.' });
      }

      const lecturer = await this._resolveLecturer(req);
      const detail = await repo.getCourseDetail(
        maLopHocPhan,
        ngayHoc,
        lecturer?.MaNguoiDung || null
      );

      if (detail?.forbidden) {
        return res.status(403).json({
          success: false,
          message: 'Bạn không được phân công giảng dạy lớp học phần này.',
        });
      }

      return res.status(200).json({
        success: true,
        ngayHoc,
        ...detail,
      });
    } catch (err) {
      console.error('Lỗi lấy chi tiết lớp học phần:', err);
      return res.status(500).json({
        success: false,
        message: 'Lỗi hệ thống khi tải danh sách sinh viên.',
      });
    }
  };

  saveAttendance = async (req, res) => {
    try {
      const maLopHocPhan = String(req.params.maLopHocPhan || '').trim();
      const ngayHoc = String(req.body.NgayHoc || req.body.ngayHoc || '').trim();
      const noiDungBuoi =
        String(req.body.NoiDungBuoi || req.body.noiDungBuoi || '').trim() || null;
      const records = Array.isArray(req.body.records) ? req.body.records : [];

      if (!maLopHocPhan || !ngayHoc || !records.length) {
        return res.status(400).json({
          success: false,
          message:
            'Thiếu mã lớp học phần, ngày học hoặc danh sách điểm danh.',
        });
      }

      const lecturer = await this._resolveLecturer(req);
      const result = await repo.saveAttendance({
        maLopHocPhan,
        maGiangVien: lecturer?.MaNguoiDung || null,
        ngayHoc,
        noiDungBuoi,
        records,
      });

      if (result.forbidden) {
        return res.status(403).json({
          success: false,
          message: 'Bạn không được phép điểm danh lớp học phần này.',
        });
      }
      if (result.notFound) {
        return res
          .status(404)
          .json({ success: false, message: 'Không tìm thấy lớp học phần.' });
      }

      return res.status(200).json({
        success: true,
        maBuoiHoc: result.maBuoiHoc,
        message: 'Đã cập nhật điểm danh và chuyên cần vào CSDL.',
      });
    } catch (err) {
      console.error('Lỗi lưu điểm danh:', err);
      return res
        .status(500)
        .json({ success: false, message: 'Không thể lưu điểm danh.' });
    }
  };

  importAttendanceExcel = async (req, res) => {
    const maLopHocPhan = String(req.params.maLopHocPhan || '').trim();
    const defaultNgayHoc =
      String(req.body.NgayHoc || req.body.ngayHoc || '').trim() ||
      new Date().toISOString().slice(0, 10);
    const noiDungBuoi =
      String(req.body.NoiDungBuoi || req.body.noiDungBuoi || '').trim() || null;

    if (!req.file || !req.file.buffer) {
      return res.status(400).json({
        success: false,
        message: 'Vui lòng đính kèm file Excel (.xlsx, .xls, .csv).',
      });
    }

    try {
      const lecturer = await this._resolveLecturer(req);
      const rawRows = this._parseExcelRows(req.file.buffer);
      if (!rawRows.length) {
        return res.status(400).json({
          success: false,
          message: 'File Excel không có dữ liệu dòng nào.',
        });
      }

      const groupedByDate = new Map();
      for (const row of rawRows) {
        const maSinhVien = String(
          this._normalizeKey(row, ['MaSinhVien', 'MSSV', 'MaSV', 'SinhVien']) ||
            ''
        ).trim();
        if (!maSinhVien) continue;

        const rawStatus = this._normalizeKey(row, [
          'TrangThai',
          'DiemDanh',
          'ChuyenCan',
          'TinhTrang',
          'Status',
        ]);
        const ghiChu = this._normalizeKey(row, ['GhiChu', 'LyDo', 'Note']);
        const rowDate = this._formatExcelDate(
          this._normalizeKey(row, ['NgayHoc', 'Ngay', 'Date']),
          defaultNgayHoc
        );

        if (!groupedByDate.has(rowDate)) {
          groupedByDate.set(rowDate, []);
        }
        groupedByDate.get(rowDate).push({
          MaSinhVien: maSinhVien,
          TrangThai: this._mapAttendanceStatusFromExcel(rawStatus),
          GhiChu: ghiChu ? String(ghiChu).trim() : '',
        });
      }

      if (!groupedByDate.size) {
        return res.status(400).json({
          success: false,
          message:
            'Không tìm thấy cột MaSinhVien / MSSV hợp lệ trong file Excel.',
        });
      }

      let totalUpdated = 0;
      for (const [ngayHoc, records] of groupedByDate.entries()) {
        const saved = await repo.saveAttendance({
          maLopHocPhan,
          maGiangVien: lecturer?.MaNguoiDung || null,
          ngayHoc,
          noiDungBuoi,
          records,
        });
        if (saved.forbidden) {
          return res.status(403).json({
            success: false,
            message: 'Bạn không được phép import điểm danh cho lớp này.',
          });
        }
        if (saved.notFound) {
          return res
            .status(404)
            .json({ success: false, message: 'Không tìm thấy lớp học phần.' });
        }
        totalUpdated += records.length;
      }

      return res.status(200).json({
        success: true,
        updatedCount: totalUpdated,
        message: `Đã cập nhật điểm danh từ Excel cho ${totalUpdated} lượt sinh viên và tính lại chuyên cần.`,
      });
    } catch (err) {
      console.error('Lỗi import điểm danh Excel:', err);
      return res.status(500).json({
        success: false,
        message: 'Không thể xử lý file Excel điểm danh.',
      });
    }
  };

  saveGrades = async (req, res) => {
    try {
      const maLopHocPhan = String(req.params.maLopHocPhan || '').trim();
      const grades = Array.isArray(req.body.grades) ? req.body.grades : [];

      if (!maLopHocPhan || !grades.length) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu mã lớp học phần hoặc danh sách điểm.',
        });
      }

      const lecturer = await this._resolveLecturer(req);
      const result = await repo.saveGrades({
        maLopHocPhan,
        maGiangVien: lecturer?.MaNguoiDung || null,
        grades,
      });

      if (result.forbidden) {
        return res.status(403).json({
          success: false,
          message: 'Bạn không được phân công chấm điểm lớp học phần này.',
        });
      }
      if (result.notFound) {
        return res
          .status(404)
          .json({ success: false, message: 'Không tìm thấy lớp học phần.' });
      }
      if (result.invalidStudent) {
        return res.status(400).json({
          success: false,
          message: `Sinh viên ${result.invalidStudent} không thuộc lớp học phần ${maLopHocPhan}.`,
        });
      }
      if (result.invalidScoreStudent) {
        return res.status(400).json({
          success: false,
          message: `Điểm của sinh viên ${result.invalidScoreStudent} phải nằm trong khoảng 0 - 10.`,
        });
      }

      return res.status(200).json({
        success: true,
        message:
          'Đã lưu điểm và cập nhật kết quả học tập / tổng kết học kỳ.',
      });
    } catch (err) {
      console.error('Lỗi lưu điểm:', err);
      return res
        .status(500)
        .json({ success: false, message: 'Không thể lưu điểm sinh viên.' });
    }
  };

  importGradesExcel = async (req, res) => {
    const maLopHocPhan = String(req.params.maLopHocPhan || '').trim();

    if (!req.file || !req.file.buffer) {
      return res.status(400).json({
        success: false,
        message: 'Vui lòng đính kèm file Excel (.xlsx, .xls, .csv).',
      });
    }

    try {
      const lecturer = await this._resolveLecturer(req);
      const rawRows = this._parseExcelRows(req.file.buffer);
      if (!rawRows.length) {
        return res.status(400).json({
          success: false,
          message: 'File Excel không có dữ liệu dòng nào.',
        });
      }

      const grades = [];
      for (const row of rawRows) {
        const maSinhVien = String(
          this._normalizeKey(row, ['MaSinhVien', 'MSSV', 'MaSV', 'SinhVien']) ||
            ''
        ).trim();
        if (!maSinhVien) continue;

        const gk = this._normalizeKey(row, [
          'DiemGiuaKy',
          'GiuaKy',
          'GK',
          'DiemGK',
          'Midterm',
        ]);
        const ck = this._normalizeKey(row, [
          'DiemCuoiKy',
          'CuoiKy',
          'CK',
          'DiemCK',
          'Thi',
          'Final',
        ]);

        grades.push({
          MaSinhVien: maSinhVien,
          DiemGiuaKy: gk === null ? '' : String(gk).replace(',', '.').trim(),
          DiemCuoiKy: ck === null ? '' : String(ck).replace(',', '.').trim(),
        });
      }

      if (!grades.length) {
        return res.status(400).json({
          success: false,
          message:
            'Không tìm thấy cột MaSinhVien / MSSV hợp lệ trong file Excel.',
        });
      }

      const saved = await repo.saveGrades({
        maLopHocPhan,
        maGiangVien: lecturer?.MaNguoiDung || null,
        grades,
      });

      if (saved.forbidden) {
        return res.status(403).json({
          success: false,
          message: 'Bạn không được phân công chấm điểm lớp học phần này.',
        });
      }
      if (saved.notFound) {
        return res
          .status(404)
          .json({ success: false, message: 'Không tìm thấy lớp học phần.' });
      }
      if (saved.invalidStudent) {
        return res.status(400).json({
          success: false,
          message: `Sinh viên ${saved.invalidStudent} không thuộc lớp học phần ${maLopHocPhan}.`,
        });
      }
      if (saved.invalidScoreStudent) {
        return res.status(400).json({
          success: false,
          message: `Điểm của sinh viên ${saved.invalidScoreStudent} phải nằm trong khoảng 0 - 10.`,
        });
      }

      return res.status(200).json({
        success: true,
        updatedCount: grades.length,
        message: `Đã import Excel và cập nhật bảng điểm cho ${grades.length} sinh viên.`,
      });
    } catch (err) {
      console.error('Lỗi import bảng điểm Excel:', err);
      return res.status(500).json({
        success: false,
        message: 'Không thể xử lý file Excel bảng điểm.',
      });
    }
  };
}

module.exports = new GiangVienController();