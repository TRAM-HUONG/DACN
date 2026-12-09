const repo = require('../repositories/covanhoctaprepository');
const CoVanHocTapModel = require('../models/covanhoctapmodel');
const { dispatchAcademicNotification } = require('../services/notificationRealtime');

class CoVanHocTapController {
  getOverview = async (req, res) => {
    try {
      const advisor = await repo.findAdvisorByKey(req.params.maCoVan);
      if (!advisor) {
        return res.status(404).json({
          success: false,
          message: 'Không tìm thấy tài khoản cố vấn học tập.',
        });
      }

      const requestedClass = String(req.query.maLopHanhChinh || '').trim();
      const requestedSem = String(req.query.maHocKy || '').trim();
      const classes = await repo.getClassesByAdvisor(advisor.MaNguoiDung);

      if (!classes.length) {
        return res.status(200).json({
          success: true,
          advisor,
          classes: [],
          activeClass: null,
          students: [],
          warningsSent: [],
        });
      }

      const activeClass =
        classes.find((c) => c.MaLopHanhChinh === requestedClass) || classes[0];

      const rawData = await repo.getClassOverviewData(
        activeClass.MaLopHanhChinh,
        requestedSem
      );

      const gradesByStudent = new Map();
      for (const g of rawData.grades) {
        const key = String(g.MaSinhVien);
        if (!gradesByStudent.has(key)) gradesByStudent.set(key, []);
        gradesByStudent.get(key).push(g);
      }

      const attByStudent = new Map();
      for (const a of rawData.attendance) {
        const key = String(a.MaSinhVien);
        if (!attByStudent.has(key)) attByStudent.set(key, []);
        attByStudent.get(key).push(a);
      }

      const parentsByStudent = new Map();
      for (const p of rawData.parents) {
        const key = String(p.MaSinhVien);
        if (!parentsByStudent.has(key)) parentsByStudent.set(key, []);
        parentsByStudent.get(key).push(p);
      }

      const students = rawData.students.map((st) => {
        const mssv = String(st.MaSinhVien);
        return CoVanHocTapModel.buildStudentOverview({
          studentRow: st,
          gradesRows: gradesByStudent.get(mssv) || [],
          attendanceRows: attByStudent.get(mssv) || [],
          parentRows: parentsByStudent.get(mssv) || [],
        });
      });

      return res.status(200).json({
        success: true,
        advisor,
        classes,
        activeClass,
        students,
        warningsSent: rawData.warningsSent,
      });
    } catch (err) {
      console.error('Lỗi lấy tổng quan cố vấn học tập:', err);
      return res.status(500).json({
        success: false,
        message: 'Lỗi hệ thống khi tải dữ liệu cố vấn học tập.',
      });
    }
  };

  sendScoreWarning = async (req, res) => {
    try {
      const advisor = await repo.findAdvisorByKey(req.params.maCoVan);
      if (!advisor) {
        return res.status(404).json({
          success: false,
          message: 'Không tìm thấy tài khoản cố vấn học tập.',
        });
      }

      const maSinhVien = String(
        req.body.MaSinhVien || req.body.maSinhVien || ''
      ).trim();
      const maHocKy =
        String(req.body.MaHocKy || req.body.maHocKy || '').trim() || '20252';
      const mucCanhBao =
        String(req.body.MucCanhBao || req.body.mucCanhBao || '').trim() ||
        'Thư cảnh báo CVHT';
      const tieuDe = String(req.body.TieuDe || req.body.tieuDe || '').trim();
      const lyDo = String(req.body.LyDo || req.body.lyDo || '').trim();
      const maMonHoc =
        String(req.body.MaMonHoc || req.body.maMonHoc || '').trim() || null;
      const maLopHocPhan =
        String(req.body.MaLopHocPhan || req.body.maLopHocPhan || '').trim() ||
        null;
      const guiPhuHuynh =
        req.body.GuiPhuHuynh === false || req.body.GuiPhuHuynh === 0 ? 0 : 1;

      if (!maSinhVien || !tieuDe || !lyDo) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu mã sinh viên, tiêu đề hoặc nội dung cảnh báo điểm số.',
        });
      }

      const result = await repo.createScoreWarning({
        maCoVan: advisor.MaNguoiDung,
        maSinhVien,
        maHocKy,
        mucCanhBao,
        tieuDe,
        lyDo,
        maMonHoc,
        maLopHocPhan,
        guiPhuHuynh,
      });

      const recipients = [
        result.studentUserCode,
        maSinhVien,
        ...(guiPhuHuynh === 1 ? result.parentUserCodes || [] : []),
      ].filter(Boolean);

      await dispatchAcademicNotification({
        recipientCodes: recipients,
        notification: {
          id: `warning_${result.maCanhBao || Date.now()}`,
          type: 'score_warning',
          senderRole: 'CVHT',
          maSinhVien,
          maLopHanhChinh:
            req.body.MaLopHanhChinh || req.body.maLopHanhChinh || null,
          title: `[${tieuDe}] - ${result.statusSummary}`,
          body: `${lyDo}\nTình trạng: ${result.statusSummary}`,
        },
      });

      return res.status(201).json({
        success: true,
        ...result,
        message:
          guiPhuHuynh === 1
            ? `Đã gửi cảnh báo & bảng điểm (HK ${maHocKy} • ${result.statusSummary}) cho sinh viên và ${result.parentCount} phụ huynh.`
            : `Đã gửi cảnh báo & bảng điểm (HK ${maHocKy} • ${result.statusSummary}) cho sinh viên.`,
      });
    } catch (err) {
      console.error('Lỗi gửi cảnh báo điểm số từ CVHT:', err);
      return res.status(500).json({
        success: false,
        message: 'Không thể lưu cảnh báo điểm số.',
      });
    }
  };
}

module.exports = new CoVanHocTapController();