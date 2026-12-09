class GiangVienModel {
  static mapScoreToGrade(total) {
    if (total >= 8.5) return { diemChu: 'A', diemHe4: 4.0, dat: true };
    if (total >= 8.0) return { diemChu: 'B+', diemHe4: 3.5, dat: true };
    if (total >= 7.0) return { diemChu: 'B', diemHe4: 3.0, dat: true };
    if (total >= 6.5) return { diemChu: 'C+', diemHe4: 2.5, dat: true };
    if (total >= 5.5) return { diemChu: 'C', diemHe4: 2.0, dat: true };
    if (total >= 5.0) return { diemChu: 'D+', diemHe4: 1.5, dat: true };
    if (total >= 4.0) return { diemChu: 'D', diemHe4: 1.0, dat: true };
    return { diemChu: 'F', diemHe4: 0.0, dat: false };
  }

  static classifyAcademicRank(cpa) {
    if (cpa >= 3.6) return 'Xuất sắc';
    if (cpa >= 3.2) return 'Giỏi';
    if (cpa >= 2.5) return 'Khá';
    if (cpa >= 2.0) return 'Trung bình';
    if (cpa >= 1.0) return 'Yếu';
    return 'Kém';
  }

  static computeAttendanceStatus({
    tongSoBuoi,
    vangKhongPhep,
    vangCoPhep,
    diTre,
  }) {
    const tongNghi = Number(vangKhongPhep || 0) + Number(vangCoPhep || 0);
    const vkp = Number(vangKhongPhep || 0);
    const dt = Number(diTre || 0);
    const total = Number(tongSoBuoi || 0);

    if (
      vkp >= 2 ||
      tongNghi >= 3 ||
      (total > 0 && (tongNghi * 100.0) / total >= 30.0)
    ) {
      return 'CamThi';
    }
    if (tongNghi >= 1 || dt >= 2) {
      return 'CanhBaoNghiNhieu';
    }
    return 'BinhThuong';
  }

  static calculateGradeRecord({ rawGk, rawCk, tyLeGK, tyLeCK }) {
    const gk =
      rawGk === null || rawGk === undefined || String(rawGk).trim() === ''
        ? null
        : Number(rawGk);
    const ck =
      rawCk === null || rawCk === undefined || String(rawCk).trim() === ''
        ? null
        : Number(rawCk);

    if (
      (gk !== null && (Number.isNaN(gk) || gk < 0 || gk > 10)) ||
      (ck !== null && (Number.isNaN(ck) || ck < 0 || ck > 10))
    ) {
      return { error: 'Điểm phải nằm trong khoảng 0 - 10.' };
    }

    let diemTongKet = null;
    let diemChu = null;
    let diemHe4 = null;
    let trangThaiMon = 'DangHoc';

    if (gk !== null && ck !== null) {
      diemTongKet = Number(((gk * tyLeGK + ck * tyLeCK) / 100.0).toFixed(2));
      const graded = this.mapScoreToGrade(diemTongKet);
      diemChu = graded.diemChu;
      diemHe4 = graded.diemHe4;
      trangThaiMon = graded.dat ? 'Dat' : 'RotMon';
    }

    return {
      gk,
      ck,
      diemTongKet,
      diemChu,
      diemHe4,
      trangThaiMon,
    };
  }
}

module.exports = GiangVienModel;