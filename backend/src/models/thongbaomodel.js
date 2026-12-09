class ThongBaoModel {
  static LOAI_THONG_BAO = [
    'ThoiKhoaBieu',
    'DanhSachGiangVienCvht',
  ];

  static toNoticeDto(row, payload = {}) {
    if (!row) return null;

    const dto = {
      MaThongBao: row.MaThongBao,
      TieuDe: row.TieuDe,
      NoiDung: row.NoiDung,
      LoaiThongBao: row.LoaiThongBao,
      DoiTuongNhan: row.DoiTuongNhan,
      MaLopHanhChinh: row.MaLopHanhChinh || null,
      TenLopHanhChinh: row.TenLopHanhChinh || null,
      MaNguoiDang: row.MaNguoiDang,
      NguoiDang: row.NguoiDang || null,
      NgayDang: row.NgayDang,
      TongNguoiNhan: Number(row.TongNguoiNhan || 0),
      SoDaDoc: Number(row.SoDaDoc || 0),
      SoDaPhanHoi: Number(row.SoDaPhanHoi || 0),
      DaDoc: Boolean(row.DaDoc),
      NgayDoc: row.NgayDoc || null,
      NoiDungPhanHoi: row.NoiDungPhanHoi || null,
      NgayPhanHoi: row.NgayPhanHoi || null,
    };

    if (row.LoaiThongBao === 'ThoiKhoaBieu') {
      dto.thoiKhoaBieu = Array.isArray(payload.thoiKhoaBieu)
        ? payload.thoiKhoaBieu
        : [];
    } else if (row.LoaiThongBao === 'DanhSachGiangVienCvht') {
      dto.danhSachGiangVien = Array.isArray(payload.danhSachGiangVien)
        ? payload.danhSachGiangVien
        : [];
      dto.coVanHocTap = Array.isArray(payload.coVanHocTap)
        ? payload.coVanHocTap
        : [];
    }

    return dto;
  }
}

module.exports = ThongBaoModel;