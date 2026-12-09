class DanhMucKhungModel {
  static normalizeDepartment(body = {}) {
    const errors = [];
    const maKhoa = (body.maKhoa || body.MaKhoa || '').trim();
    const tenKhoa = (body.tenKhoa || body.TenKhoa || '').trim();
    const moTa = (body.moTa || body.MoTa || '').trim();

    if (!maKhoa) errors.push('Mã khoa là bắt buộc.');
    if (!tenKhoa) errors.push('Tên khoa là bắt buộc.');

    return {
      isValid: errors.length === 0,
      errors,
      data: { maKhoa, tenKhoa, moTa },
    };
  }

  static normalizeMajor(body = {}) {
    const errors = [];
    const maNganh = (body.maNganh || body.MaNganh || '').trim();
    const maKhoa = (body.maKhoa || body.MaKhoa || '').trim();
    const tenNganh = (body.tenNganh || body.TenNganh || '').trim();
    const tongTinChiRaw =
      body.tongTinChiYeuCau !== undefined
        ? body.tongTinChiYeuCau
        : body.TongTinChiYeuCau;
    const tongTinChiYeuCau =
      tongTinChiRaw === undefined || tongTinChiRaw === ''
        ? 120
        : Number(tongTinChiRaw);

    if (!maNganh) errors.push('Mã ngành là bắt buộc.');
    if (!maKhoa) errors.push('Vui lòng chọn khoa quản lý.');
    if (!tenNganh) errors.push('Tên ngành là bắt buộc.');
    if (Number.isNaN(tongTinChiYeuCau) || tongTinChiYeuCau < 1) {
      errors.push('Tổng tín chỉ yêu cầu phải lớn hơn 0.');
    }

    return {
      isValid: errors.length === 0,
      errors,
      data: { maNganh, maKhoa, tenNganh, tongTinChiYeuCau },
    };
  }

  static normalizeSubject(body = {}) {
    const errors = [];
    const maMonHoc = (body.maMonHoc || body.MaMonHoc || '').trim();
    const maKhoa = (body.maKhoa || body.MaKhoa || '').trim();
    const tenMonHoc = (body.tenMonHoc || body.TenMonHoc || '').trim();

    const soTinChi = Number(
      body.soTinChi !== undefined ? body.soTinChi : body.SoTinChi ?? 3
    );
    const soTietLyThuyet = Number(
      body.soTietLyThuyet !== undefined
        ? body.soTietLyThuyet
        : body.SoTietLyThuyet ?? 30
    );
    const soTietThucHanh = Number(
      body.soTietThucHanh !== undefined
        ? body.soTietThucHanh
        : body.SoTietThucHanh ?? 15
    );
    const tyLeGiuaKy = Number(
      body.tyLeGiuaKy !== undefined ? body.tyLeGiuaKy : body.TyLeGiuaKy ?? 30
    );
    const tyLeCuoiKy = Number(
      body.tyLeCuoiKy !== undefined ? body.tyLeCuoiKy : body.TyLeCuoiKy ?? 70
    );

    if (!maMonHoc) errors.push('Mã học phần là bắt buộc.');
    if (!tenMonHoc) errors.push('Tên học phần là bắt buộc.');
    if (Number.isNaN(soTinChi) || soTinChi < 1 || soTinChi > 15) {
      errors.push('Số tín chỉ phải từ 1 đến 15.');
    }
    if (Number.isNaN(soTietLyThuyet) || soTietLyThuyet < 0) {
      errors.push('Số tiết lý thuyết không hợp lệ.');
    }
    if (Number.isNaN(soTietThucHanh) || soTietThucHanh < 0) {
      errors.push('Số tiết thực hành không hợp lệ.');
    }
    if (
      Number.isNaN(tyLeGiuaKy) ||
      Number.isNaN(tyLeCuoiKy) ||
      Math.round(tyLeGiuaKy + tyLeCuoiKy) !== 100
    ) {
      errors.push('Tổng tỷ lệ giữa kỳ và cuối kỳ mặc định phải bằng 100%.');
    }

    return {
      isValid: errors.length === 0,
      errors,
      data: {
        maMonHoc,
        maKhoa,
        tenMonHoc,
        soTinChi,
        soTietLyThuyet,
        soTietThucHanh,
        tyLeGiuaKy: Math.round(tyLeGiuaKy),
        tyLeCuoiKy: Math.round(tyLeCuoiKy),
        moTa: (body.moTa || body.MoTa || '').trim(),
      },
    };
  }

  static normalizeCurriculumItem(body = {}) {
    const errors = [];
    const maNganh = (body.maNganh || body.MaNganh || '').trim();
    const maMonHoc = (body.maMonHoc || body.MaMonHoc || '').trim();
    const hocKyDuKien = Number(
      body.hocKyDuKien !== undefined
        ? body.hocKyDuKien
        : body.HocKyDuKien ?? 1
    );
    const batBuoc =
      body.batBuoc !== undefined
        ? Boolean(body.batBuoc)
        : body.BatBuoc !== undefined
          ? Boolean(body.BatBuoc)
          : true;

    if (!maNganh) errors.push('Vui lòng chọn ngành học.');
    if (!maMonHoc) errors.push('Vui lòng chọn học phần.');
    if (Number.isNaN(hocKyDuKien) || hocKyDuKien < 1 || hocKyDuKien > 12) {
      errors.push('Học kỳ dự kiến phải từ 1 đến 12.');
    }

    return {
      isValid: errors.length === 0,
      errors,
      data: {
        maNganh,
        maMonHoc,
        hocKyDuKien,
        batBuoc,
      },
    };
  }
}

module.exports = DanhMucKhungModel;