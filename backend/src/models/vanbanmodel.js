class VanBanModel {
  constructor(row) {
    this.maVanBan = row.MaVanBan;
    this.soKyHieu = row.SoKyHieu || '';
    this.tieuDe = row.TieuDe;
    this.loaiVanBan = row.LoaiVanBan || 'Thông báo';
    this.ngayBanHanh = row.NgayBanHanh;
    this.noiDungTomTat = row.NoiDungTomTat || '';
    this.tenFileDinhKem = row.TenFileDinhKem || null;
  }

  static fromRow(row) {
    if (!row) return null;
    return new VanBanModel(row);
  }
}

module.exports = VanBanModel;