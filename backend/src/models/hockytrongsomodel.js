class HocKyTrongSoModel {
  static normalizeSemester(body = {}) {
    const errors = [];
    const maHocKy = (body.maHocKy || body.MaHocKy || '').trim();
    const tenHocKy = (body.tenHocKy || body.TenHocKy || '').trim();
    const namHoc = (body.namHoc || body.NamHoc || '').trim();
    const ngayBatDau = (body.ngayBatDau || body.NgayBatDau || '').trim() || null;
    const ngayKetThuc =
      (body.ngayKetThuc || body.NgayKetThuc || '').trim() || null;
    const trangThaiHocKy = (
      body.trangThaiHocKy ||
      body.TrangThaiHocKy ||
      ''
    ).trim();

    if (!maHocKy) errors.push('Mã học kỳ là bắt buộc.');
    if (!tenHocKy) errors.push('Tên học kỳ là bắt buộc.');
    if (!namHoc) errors.push('Năm học là bắt buộc.');
    if (ngayBatDau && ngayKetThuc && ngayBatDau > ngayKetThuc) {
      errors.push('Ngày bắt đầu không được lớn hơn ngày kết thúc.');
    }

    return {
      isValid: errors.length === 0,
      errors,
      data: {
        maHocKy,
        tenHocKy,
        namHoc,
        ngayBatDau,
        ngayKetThuc,
        trangThaiHocKy,
        laHocKyHienHanh: Boolean(
          body.laHocKyHienHanh !== undefined
            ? body.laHocKyHienHanh
            : body.LaHocKyHienHanh
        ),
        trangThaiHoatDong:
          body.trangThaiHoatDong !== undefined
            ? Boolean(body.trangThaiHoatDong)
            : body.TrangThaiHoatDong !== undefined
              ? Boolean(body.TrangThaiHoatDong)
              : true,
      },
    };
  }

  static normalizeWeight(body = {}) {
    const errors = [];
    const maHocKy = (body.maHocKy || body.MaHocKy || '').trim();
    const maMonHoc = (body.maMonHoc || body.MaMonHoc || '').trim();
    const ghiChu = (body.ghiChu || body.GhiChu || '').trim();

    const cc = Number(
      body.trongSoChuyenCan !== undefined ? body.trongSoChuyenCan : 0
    );
    const gk = Number(
      body.trongSoGiuaKy !== undefined
        ? body.trongSoGiuaKy
        : body.TyLeGiuaKy ?? 30
    );
    const ck = Number(
      body.trongSoCuoiKy !== undefined
        ? body.trongSoCuoiKy
        : body.TyLeCuoiKy ?? 70
    );

    if (!maHocKy) errors.push('Vui lòng chọn học kỳ.');
    if (!maMonHoc) errors.push('Vui lòng chọn môn học.');
    if (Number.isNaN(gk) || Number.isNaN(ck) || gk < 0 || ck < 0) {
      errors.push('Tỷ lệ giữa kỳ và cuối kỳ phải là số không âm.');
    } else if (Math.round(cc + gk + ck) !== 100) {
      errors.push('Tổng trọng số phải bằng 100%.');
    }

    return {
      isValid: errors.length === 0,
      errors,
      data: {
        maHocKy,
        maMonHoc,
        trongSoChuyenCan: cc,
        trongSoGiuaKy: Math.round(gk),
        trongSoCuoiKy: Math.round(ck),
        ghiChu,
      },
    };
  }

  static normalizeScheduleSlot(body = {}) {
    const errors = [];
    const maLopHocPhan = (
      body.maLopHocPhan ||
      body.MaLopHocPhan ||
      ''
    ).trim();
    const thuTrongTuan = Number(
      body.thuTrongTuan !== undefined
        ? body.thuTrongTuan
        : body.ThuTrongTuan ?? 2
    );
    const tietBatDau = Number(
      body.tietBatDau !== undefined ? body.tietBatDau : body.TietBatDau ?? 1
    );
    const soTiet = Number(
      body.soTiet !== undefined ? body.soTiet : body.SoTiet ?? 2
    );
    const phongHoc = (body.phongHoc || body.PhongHoc || '').trim();
    const ghiChu = (body.ghiChu || body.GhiChu || '').trim();

    if (!maLopHocPhan) errors.push('Vui lòng chọn lớp học phần.');
    if (Number.isNaN(thuTrongTuan) || thuTrongTuan < 2 || thuTrongTuan > 8) {
      errors.push('Thứ trong tuần phải từ 2 đến 8 (Chủ nhật).');
    }
    if (Number.isNaN(tietBatDau) || tietBatDau < 1 || tietBatDau > 15) {
      errors.push('Tiết bắt đầu phải từ 1 đến 15.');
    }
    if (Number.isNaN(soTiet) || soTiet < 1 || soTiet > 6) {
      errors.push('Số tiết phải từ 1 đến 6.');
    }
    if (tietBatDau + soTiet - 1 > 15) {
      errors.push('Tiết kết thúc không được vượt quá tiết 15.');
    }

    return {
      isValid: errors.length === 0,
      errors,
      data: {
        maLopHocPhan,
        thuTrongTuan,
        tietBatDau,
        soTiet,
        phongHoc,
        ghiChu,
      },
    };
  }
}

module.exports = HocKyTrongSoModel;