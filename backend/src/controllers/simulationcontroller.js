const simulationRepository = require('../repositories/simulationrepository');
const SimulationModel = require('../models/simulationmodel');

class SimulationController {
  async getSimulationContext(req, res) {
    try {
      const maSinhVien = (
        req.params.maSinhVien ||
        req.params.mssv ||
        req.query.maSinhVien ||
        ''
      ).trim();

      if (!maSinhVien) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu mã sinh viên.',
        });
      }

      const bundle = await simulationRepository.getStudentAndSummary(maSinhVien);
      if (!bundle || !bundle.student) {
        return res.status(404).json({
          success: false,
          message: 'Không tìm thấy thông tin sinh viên.',
        });
      }

      const rawCurriculum = await simulationRepository.getCurriculumByMajor(
        bundle.student.MaNganh,
        maSinhVien
      );

      const history = await simulationRepository.getHistoryByStudent(maSinhVien);

      const curriculumCourses = rawCurriculum.map((r) =>
        SimulationModel.toCurriculumCourse(r)
      );

      const plannedSemesters = [];
      for (const c of curriculumCourses) {
        if (!plannedSemesters.includes(c.hocKyDuKien)) {
          plannedSemesters.push(c.hocKyDuKien);
        }
      }

      const latestSummary = bundle.semestersSummary[0] || {};
      const currentCpa = Number(latestSummary.DiemCPA ?? 0);
      const currentCreditsEarned = Number(latestSummary.SoTinChiTichLuy ?? 0);
      const currentCreditsDebt = Number(latestSummary.SoTinChiNo ?? 0);

      const formattedResults = bundle.courseResults.map((r) => {
        const gkWeight = Number(r.TyLeGiuaKy ?? 30);
        const ckWeight = Number(r.TyLeCuoiKy ?? 70);
        const gk =
          r.DiemGiuaKy !== null && r.DiemGiuaKy !== undefined
            ? Number(r.DiemGiuaKy)
            : null;
        const ck =
          r.DiemCuoiKy !== null && r.DiemCuoiKy !== undefined
            ? Number(r.DiemCuoiKy)
            : null;
        const total =
          r.DiemTongKet !== null && r.DiemTongKet !== undefined
            ? Number(r.DiemTongKet)
            : SimulationModel.calcFinalScore10(gk, ck, gkWeight, ckWeight);
        const gradeInfo =
          total !== null
            ? SimulationModel.score10ToGrade(total)
            : {
                letter: r.DiemChu || null,
                gpa4: r.DiemHe4 != null ? Number(r.DiemHe4) : null,
              };

        return {
          maHocKy: r.MaHocKy,
          tenHocKy: r.TenHocKy || '',
          maMonHoc: r.MaMonHoc,
          tenMonHoc: r.TenMonHoc,
          soTinChi: Number(r.SoTinChi || 0),
          maMonTienQuyet: r.MaMonTienQuyet || null,
          maLopHocPhan: r.MaLopHocPhan,
          tenNhom: r.TenNhom || '',
          loaiHoc: r.LoaiHoc || 'HocMoi',
          tyLeGiuaKy: gkWeight,
          tyLeCuoiKy: ckWeight,
          diemGiuaKy: gk,
          diemCuoiKy: ck,
          diemTongKet: total,
          diemChu: r.DiemChu || gradeInfo.letter,
          diemHe4:
            r.DiemHe4 !== null && r.DiemHe4 !== undefined
              ? Number(r.DiemHe4)
              : gradeInfo.gpa4,
          trangThaiMon: r.TrangThaiMon || 'DangHoc',
        };
      });

      return res.status(200).json({
        success: true,
        student: bundle.student,
        baseline: {
          currentCpa,
          currentCreditsEarned,
          currentCreditsDebt,
          xepLoaiHocLuc: latestSummary.XepLoaiHocLuc || 'Chưa xếp loại',
          latestSemesterCode: latestSummary.MaHocKy || null,
        },
        semestersSummary: bundle.semestersSummary,
        courseResults: formattedResults,
        plannedSemesters,
        curriculumCourses,
        history,
      });
    } catch (error) {
      console.error('Lỗi lấy dữ liệu mô phỏng:', error);
      return res.status(500).json({
        success: false,
        message: 'Lỗi hệ thống khi tải dữ liệu mô phỏng.',
      });
    }
  }

  async getSimulationHistory(req, res) {
    try {
      const maSinhVien = (
        req.params.maSinhVien ||
        req.query.maSinhVien ||
        ''
      ).trim();

      if (!maSinhVien) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu mã sinh viên.',
        });
      }

      const history = await simulationRepository.getHistoryByStudent(maSinhVien);
      return res.status(200).json({
        success: true,
        history,
      });
    } catch (error) {
      console.error('Lỗi lấy lịch sử mô phỏng:', error);
      return res.status(500).json({
        success: false,
        message: 'Lỗi hệ thống khi tải lịch sử mô phỏng.',
      });
    }
  }

  async saveSimulationHistory(req, res) {
    try {
      const body = req.body || {};
      const maSinhVien = (body.maSinhVien || '').trim();
      if (!maSinhVien) {
        return res.status(400).json({
          success: false,
          message: 'Thiếu mã sinh viên.',
        });
      }

      const hocKyNum = Number(body.hocKyDuKien ?? 1);
      const hocKyDuKien = Number.isNaN(hocKyNum) ? 1 : hocKyNum;
      const chiTietMon = Array.isArray(body.chiTietMon) ? body.chiTietMon : [];
      const tenKichBan =
        (body.tenKichBan || '').toString().trim() ||
        `Kịch bản HK dự kiến ${hocKyDuKien}`;

      const safeNum = (val, fallback = 0) => {
        const n = Number(val);
        return Number.isNaN(n) ? fallback : n;
      };

      const history = await simulationRepository.createHistory({
        maSinhVien,
        hocKyDuKien,
        tenKichBan: tenKichBan.slice(0, 150),
        cpaHienTai: safeNum(body.cpaHienTai, 0),
        cpaDuKien: safeNum(body.cpaDuKien, 0),
        gpaMoPhong: safeNum(body.gpaMoPhong, 0),
        cpaMucTieu:
          body.cpaMucTieu === null || body.cpaMucTieu === undefined
            ? null
            : safeNum(body.cpaMucTieu, 2.5),
        tinChiTichLuyDuKien: Math.trunc(safeNum(body.tinChiTichLuyDuKien, 0)),
        tinChiNoDuKien: Math.trunc(safeNum(body.tinChiNoDuKien, 0)),
        chiTietMon,
      });

      return res.status(201).json({
        success: true,
        message: 'Đã lưu lịch sử mô phỏng.',
        history,
      });
    } catch (error) {
      console.error('Lỗi lưu lịch sử mô phỏng:', error);
      return res.status(500).json({
        success: false,
        message: 'Lỗi hệ thống khi lưu lịch sử mô phỏng.',
      });
    }
  }
  async deleteSimulationHistory(req, res) {
    try {
      const id = Number(req.params.id);
      if (!id || Number.isNaN(id)) {
        return res.status(400).json({
          success: false,
          message: 'ID lịch sử mô phỏng không hợp lệ.',
        });
      }

      const deleted = await simulationRepository.deleteHistoryById(id);
      if (!deleted) {
        return res.status(404).json({
          success: false,
          message: 'Không tìm thấy kịch bản mô phỏng để xóa.',
        });
      }

      return res.status(200).json({
        success: true,
        message: 'Đã xóa lịch sử mô phỏng.',
      });
    } catch (error) {
      console.error('Lỗi xóa lịch sử mô phỏng:', error);
      return res.status(500).json({
        success: false,
        message: 'Lỗi hệ thống khi xóa lịch sử mô phỏng.',
      });
    }
  }
}

module.exports = new SimulationController();