class PhuHuynhModel {
  static toStudentProfile(row) {
    if (!row) return null;
    return {
      MaPhuHuynh: row.MaPhuHuynh,
      MoiQuanHe: row.MoiQuanHe,
      LaLienHeChinh: Boolean(row.LaLienHeChinh),
      MaSinhVien: row.MaSinhVien,
      HoTenSinhVien: row.HoTenSinhVien,
      EmailSinhVien: row.EmailSinhVien,
      SdtSinhVien: row.SdtSinhVien,
      NgayNhapHoc: row.NgayNhapHoc,
      TrangThaiHocTap: row.TrangThaiHocTap,
      MaLopHanhChinh: row.MaLopHanhChinh,
      TenLopHanhChinh: row.TenLopHanhChinh,
      KhoaHoc: row.KhoaHoc,
      MaNganh: row.MaNganh,
      TenNganh: row.TenNganh,
      MaKhoa: row.MaKhoa,
      TenKhoa: row.TenKhoa,
      MaCoVanHocTap: row.MaCoVanHocTap || null,
      TenCoVanHocTap: row.TenCoVanHocTap || null,
      EmailCoVanHocTap: row.EmailCoVanHocTap || null,
      SdtCoVanHocTap: row.SdtCoVanHocTap || null,
    };
  }

  static isStudentWarningItem(item) {
    if (!item) return false;
    const type = String(
      item.LoaiCanhBao || item.LoaiThongBao || ''
    ).toLowerCase();
    const category = String(item.PhanLoaiVanDe || '').toLowerCase();
    const text = `${item.TieuDe || ''} ${item.LyDo || ''} ${
      item.NoiDung || ''
    } ${item.MucCanhBao || ''}`.toLowerCase();

    if (
      [
        'hocphan',
        'thucovanhoctap',
        'phongdaotao',
        'congtacsinhvien',
        'ngoaihocvu',
      ].includes(type)
    ) {
      return true;
    }

    const keywords = [
      'rớt môn',
      'rot mon',
      'nợ môn',
      'no mon',
      'nợ tín chỉ',
      'no tin chi',
      'nguy cơ rớt',
      'nguy co rot',
      'nghỉ quá',
      'nghi qua',
      'quá giới hạn',
      'qua gioi han',
      'vắng',
      'vang',
      'chuyên cần',
      'chuyen can',
      'cảnh báo',
      'canh bao',
      'gpa',
      'cpa',
      'điểm thấp',
      'diem thap',
    ];
    return keywords.some(
      (kw) => category.includes(kw) || text.includes(kw)
    );
  }
}

module.exports = PhuHuynhModel;