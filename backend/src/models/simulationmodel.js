class SimulationModel {
  static calcFinalScore10(gk, ck, gkWeight = 30, ckWeight = 70) {
    if (gk === null || gk === undefined || ck === null || ck === undefined) {
      return null;
    }
    const nGk = Number(gk);
    const nCk = Number(ck);
    if (Number.isNaN(nGk) || Number.isNaN(nCk)) return null;

    const wGk = Number(gkWeight ?? 30) / 100;
    const wCk = Number(ckWeight ?? 70) / 100;
    return Number((nGk * wGk + nCk * wCk).toFixed(2));
  }

  static score10ToGrade(score10) {
    if (score10 === null || score10 === undefined || Number.isNaN(Number(score10))) {
      return { letter: null, gpa4: null, passed: null };
    }
    const s = Number(score10);
    if (s >= 9.0) return { letter: 'A+', gpa4: 4.0, passed: true };
    if (s >= 8.5) return { letter: 'A', gpa4: 4.0, passed: true };
    if (s >= 8.0) return { letter: 'B+', gpa4: 3.5, passed: true };
    if (s >= 7.0) return { letter: 'B', gpa4: 3.0, passed: true };
    if (s >= 6.5) return { letter: 'C+', gpa4: 2.5, passed: true };
    if (s >= 5.5) return { letter: 'C', gpa4: 2.0, passed: true };
    if (s >= 5.0) return { letter: 'D+', gpa4: 1.5, passed: true };
    if (s >= 4.0) return { letter: 'D', gpa4: 1.0, passed: true };
    return { letter: 'F', gpa4: 0.0, passed: false };
  }

  static toCurriculumCourse(row) {
    const gkWeight = Number(row.TyLeGiuaKyHieuLuc ?? row.TyLeGiuaKy ?? 30);
    const ckWeight = Number(row.TyLeCuoiKyHieuLuc ?? row.TyLeCuoiKy ?? 70);
    const gk =
      row.DiemGiuaKy !== null && row.DiemGiuaKy !== undefined
        ? Number(row.DiemGiuaKy)
        : null;
    const ck =
      row.DiemCuoiKy !== null && row.DiemCuoiKy !== undefined
        ? Number(row.DiemCuoiKy)
        : null;
    const total =
      row.DiemTongKet !== null && row.DiemTongKet !== undefined
        ? Number(row.DiemTongKet)
        : this.calcFinalScore10(gk, ck, gkWeight, ckWeight);

    const gradeInfo =
      total !== null
        ? this.score10ToGrade(total)
        : { letter: row.DiemChu || null, gpa4: row.DiemHe4 != null ? Number(row.DiemHe4) : null, passed: null };

    return {
      maMonHoc: row.MaMonHoc,
      tenMonHoc: row.TenMonHoc,
      soTinChi: Number(row.SoTinChi || 0),
      maMonTienQuyet: row.MaMonTienQuyet || null,
      hocKyDuKien: Number(row.HocKyDuKien || 1),
      batBuoc: Boolean(row.BatBuoc),
      maHocKyDaHoc: row.MaHocKyDaHoc || null,
      trangThaiMon: row.TrangThaiMon || 'ChuaHoc',
      tyLeGiuaKy: gkWeight,
      tyLeCuoiKy: ckWeight,
      diemGiuaKy: gk,
      diemCuoiKy: ck,
      diemTongKet: total,
      diemChu: row.DiemChu || gradeInfo.letter,
      diemHe4: gradeInfo.gpa4,
    };
  }
}

module.exports = SimulationModel;