class CoVanHocTapModel {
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

  static buildStudentOverview({
    studentRow,
    gradesRows = [],
    attendanceRows = [],
    parentRows = [],
  }) {
    const attList = (attendanceRows || []).map((a) => {
      const status = this.computeAttendanceStatus({
        tongSoBuoi: a.TongSoBuoi,
        vangKhongPhep: a.SoBuoiVangKhongPhep,
        vangCoPhep: a.SoBuoiVangCoPhep,
        diTre: a.SoBuoiDiTre,
      });
      return {
        ...a,
        TrangThaiChuyenCan: status,
        BiCamThi: status === 'CamThi',
        CanhBaoNghiNhieu: status !== 'BinhThuong',
      };
    });

    const gradesList = gradesRows || [];
    const monCamThi = attList.filter((x) => x.BiCamThi);
    const monNghiNhieu = attList.filter((x) => x.CanhBaoNghiNhieu);
    const monRotOrThap = gradesList.filter(
      (g) =>
        g.TrangThaiMon === 'RotMon' ||
        (g.DiemTongKet !== null &&
          g.DiemTongKet !== undefined &&
          Number(g.DiemTongKet) < 5.0) ||
        (g.DiemGiuaKy !== null &&
          g.DiemGiuaKy !== undefined &&
          Number(g.DiemGiuaKy) < 4.0)
    );

    return {
      ...studentRow,
      bangDiem: gradesList,
      chuyenCan: attList,
      monCamThi,
      monNghiNhieu,
      monRotOrThap,
      phuHuynh: parentRows || [],
    };
  }
}

module.exports = CoVanHocTapModel;