class MonHocKhungModel {
  constructor(row) {
    this.hocKyDuKien = Number(row.HocKyDuKien) || 1;
    this.batBuoc = row.BatBuoc === true || row.BatBuoc === 1;
    this.maMonHoc = row.MaMonHoc;
    this.tenMonHoc = row.TenMonHoc;
    this.soTinChi = Number(row.SoTinChi) || 0;
    this.soTietLyThuyet = Number(row.SoTietLyThuyet) || 0;
    this.soTietThucHanh = Number(row.SoTietThucHanh) || 0;
    this.maMonTienQuyet = row.MaMonTienQuyet || null;
  }
}

class LopHanhChinhModel {
  constructor(row) {
    this.maLopHanhChinh = row.MaLopHanhChinh;
    this.tenLopHanhChinh = row.TenLopHanhChinh;
    this.khoaHoc = row.KhoaHoc;
    this.maCoVanHocTap = row.MaCoVanHocTap || null;
  }
}

class NganhHocModel {
  constructor({
    MaNganh,
    TenNganh,
    MaKhoa,
    TenKhoa = '',
    TongTinChiYeuCau = 0,
    chuongTrinhKhung = [],
    lopHanhChinh = [],
  }) {
    this.maNganh = MaNganh;
    this.tenNganh = TenNganh;
    this.maKhoa = MaKhoa;
    this.tenKhoa = TenKhoa;
    this.tongTinChiYeuCau = Number(TongTinChiYeuCau) || 0;
    this.chuongTrinhKhung = chuongTrinhKhung.map(
      (item) => (item instanceof MonHocKhungModel ? item : new MonHocKhungModel(item))
    );
    this.lopHanhChinh = lopHanhChinh.map(
      (item) => (item instanceof LopHanhChinhModel ? item : new LopHanhChinhModel(item))
    );
  }

  static fromRow(row) {
    if (!row) return null;
    return new NganhHocModel(row);
  }

  static fromDetail({ nganh, chuongTrinhKhung = [], lopHanhChinh = [] }) {
    if (!nganh) return null;
    return new NganhHocModel({
      ...nganh,
      chuongTrinhKhung,
      lopHanhChinh,
    });
  }
}

module.exports = {
  NganhHocModel,
  MonHocKhungModel,
  LopHanhChinhModel,
};