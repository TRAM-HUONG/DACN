class WarningModel {
  static computeMinFinalExamScore(gk, ck, gkWeight, ckWeight, targetTotal = 4.0) {
    const wGk = Number(gkWeight ?? 30) / 100;
    const wCk = Number(ckWeight ?? 70) / 100;
    if (wCk <= 0) return null;

    if (gk !== null && gk !== undefined && ck !== null && ck !== undefined) {
      return null;
    }

    if (gk !== null && gk !== undefined) {
      const needed = (targetTotal - Number(gk) * wGk) / wCk;
      return Math.max(0, Math.min(10, Number(needed.toFixed(2))));
    }

    return null;
  }

  static toWarningItem(row) {
    if (!row) return null;
    const gk = row.DiemGiuaKy !== null && row.DiemGiuaKy !== undefined ? Number(row.DiemGiuaKy) : null;
    const ck = row.DiemCuoiKy !== null && row.DiemCuoiKy !== undefined ? Number(row.DiemCuoiKy) : null;
    const total = row.DiemTongKet !== null && row.DiemTongKet !== undefined ? Number(row.DiemTongKet) : null;
    const gkWeight = Number(row.TyLeGiuaKyApDung ?? row.TyLeGiuaKy ?? 30);
    const ckWeight = Number(row.TyLeCuoiKyApDung ?? row.TyLeCuoiKy ?? 70);

    const minFinalForPass = this.computeMinFinalExamScore(gk, ck, gkWeight, ckWeight, 4.0);
    const isFailed = row.TrangThaiMon === 'RotMon' || (total !== null && total < 4.0);
    const isAtRisk =
      !isFailed &&
      ((gk !== null && gk < 4.0) ||
        (minFinalForPass !== null && minFinalForPass >= 7.0) ||
        (total !== null && total < 5.0));

    return {
      maCanhBao: row.MaCanhBao,
      maSinhVien: row.MaSinhVien,
      maHocKy: row.MaHocKy || '',
      tenHocKy: row.TenHocKy || '',
      loaiCanhBao: row.LoaiCanhBao || 'HocPhan',
      phanLoaiVanDe: row.PhanLoaiVanDe || '',
      mucCanhBao: row.MucCanhBao || '',
      tieuDe: row.TieuDe || '',
      lyDo: row.LyDo || '',
      maNguoiGui: row.MaNguoiGui || null,
      tenNguoiGui: row.TenNguoiGui || 'Hệ thống tự động',
      vaiTroNguoiGui: row.VaiTroNguoiGui || 'System',
      maMonHoc: row.MaMonHoc || null,
      tenMonHoc: row.TenMonHoc || null,
      soTinChi: row.SoTinChi !== null && row.SoTinChi !== undefined ? Number(row.SoTinChi) : null,
      maMonTienQuyet: row.MaMonTienQuyet || null,
      maLopHocPhan: row.MaLopHocPhan || null,
      tenNhom: row.TenNhom || null,
      tyLeGiuaKy: gkWeight,
      tyLeCuoiKy: ckWeight,
      diemGiuaKy: gk,
      diemCuoiKy: ck,
      diemTongKet: total,
      diemChu: row.DiemChu || null,
      diemHe4: row.DiemHe4 !== null && row.DiemHe4 !== undefined ? Number(row.DiemHe4) : null,
      trangThaiMon: row.TrangThaiMon || null,
      minFinalForPass,
      isFailed,
      isAtRisk,
      daDoc: Boolean(row.DaDoc),
      daXuLy: Boolean(row.DaXuLy),
      ngayTao: row.NgayTao,
      ngayXuLy: row.NgayXuLy || null,
    };
  }

  static toCourseRiskItem(row) {
    if (!row) return null;
    const gk = row.DiemGiuaKy !== null && row.DiemGiuaKy !== undefined ? Number(row.DiemGiuaKy) : null;
    const ck = row.DiemCuoiKy !== null && row.DiemCuoiKy !== undefined ? Number(row.DiemCuoiKy) : null;
    const total = row.DiemTongKet !== null && row.DiemTongKet !== undefined ? Number(row.DiemTongKet) : null;
    const gkWeight = Number(row.TyLeGiuaKyApDung ?? row.TyLeGiuaKy ?? 30);
    const ckWeight = Number(row.TyLeCuoiKyApDung ?? row.TyLeCuoiKy ?? 70);
    const minFinalForPass = this.computeMinFinalExamScore(gk, ck, gkWeight, ckWeight, 4.0);

    const isFailed = row.TrangThaiMon === 'RotMon' || (total !== null && total < 4.0);
    const isAtRisk =
      !isFailed &&
      ((gk !== null && gk < 4.0) ||
        (minFinalForPass !== null && minFinalForPass >= 7.0) ||
        (total !== null && total < 5.0));

    if (!isFailed && !isAtRisk) return null;

    let riskReason = '';
    if (isFailed) {
      riskReason =
        total !== null
          ? `Điểm tổng kết ${total.toFixed(2)} (${row.DiemChu || 'F'}) dưới ngưỡng đạt 4.0.`
          : 'Môn học đang ở trạng thái rớt môn.';
    } else if (gk !== null && gk < 4.0) {
      riskReason =
        minFinalForPass !== null
          ? `Điểm giữa kỳ ${gk.toFixed(2)} thấp; cần đạt tối thiểu ${minFinalForPass.toFixed(2)} điểm cuối kỳ (${gkWeight}% GK / ${ckWeight}% CK) để qua môn.`
          : `Điểm giữa kỳ ${gk.toFixed(2)} dưới mức an toàn.`;
    } else if (minFinalForPass !== null && minFinalForPass >= 7.0) {
      riskReason = `Cần đạt tối thiểu ${minFinalForPass.toFixed(2)} điểm cuối kỳ để tổng kết đạt 4.0.`;
    } else {
      riskReason = `Điểm tổng kết hiện tại ${total !== null ? total.toFixed(2) : '-'} ở mức cần cải thiện.`;
    }

    return {
      maHocKy: row.MaHocKy,
      tenHocKy: row.TenHocKy || '',
      maMonHoc: row.MaMonHoc,
      tenMonHoc: row.TenMonHoc,
      soTinChi: Number(row.SoTinChi || 0),
      maMonTienQuyet: row.MaMonTienQuyet || null,
      maLopHocPhan: row.MaLopHocPhan,
      tenNhom: row.TenNhom || '',
      tyLeGiuaKy: gkWeight,
      tyLeCuoiKy: ckWeight,
      diemGiuaKy: gk,
      diemCuoiKy: ck,
      diemTongKet: total,
      diemChu: row.DiemChu || null,
      diemHe4: row.DiemHe4 !== null && row.DiemHe4 !== undefined ? Number(row.DiemHe4) : null,
      trangThaiMon: row.TrangThaiMon || 'DangHoc',
      minFinalForPass,
      isFailed,
      isAtRisk,
      riskReason,
    };
  }
}

module.exports = WarningModel;