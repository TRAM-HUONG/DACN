class ThoiKhoaBieuModel {
  static parseThuTrongTuan(lichHoc) {
    if (!lichHoc || typeof lichHoc !== 'string') return null;
    const match = lichHoc.match(/Thứ\s*([2-8])|Chủ\s*nhật/i);
    if (!match) return null;
    if (/Chủ\s*nhật/i.test(match[0])) return 8;
    return Number(match[1]) || null;
  }

  static toItem(row) {
    if (!row) return null;
    const thuSo = row.ThuTrongTuan ?? this.parseThuTrongTuan(row.LichHoc);

    return {
      maDangKy: row.MaDangKy,
      maSinhVien: row.MaSinhVien,
      loaiHoc: row.LoaiHoc || 'HocMoi',
      maHocKy: row.MaHocKy,
      tenHocKy: row.TenHocKy || '',
      namHoc: row.NamHoc || '',
      trangThaiHocKy: row.TrangThaiHocKy || '',
      maLopHocPhan: row.MaLopHocPhan,
      tenNhom: row.TenNhom || '',
      maMonHoc: row.MaMonHoc,
      tenMonHoc: row.TenMonHoc || '',
      soTinChi: row.SoTinChi ?? 0,
      soTietLyThuyet: row.SoTietLyThuyet ?? 0,
      soTietThucHanh: row.SoTietThucHanh ?? 0,
      phongHoc: row.PhongHoc || 'Đang cập nhật',
      lichHoc: row.LichHoc || 'Chưa xếp lịch',
      thuTrongTuan: thuSo,
      maGiangVien: row.MaGiangVien || null,
      tenGiangVien: row.TenGiangVien || 'Đang cập nhật',
      trangThaiMon: row.TrangThaiMon || 'DangHoc',
      diemTongKet: row.DiemTongKet ?? null,
    };
  }

  static toList(rows) {
    if (!Array.isArray(rows)) return [];
    return rows.map((row) => this.toItem(row)).filter(Boolean);
  }
}

module.exports = ThoiKhoaBieuModel;