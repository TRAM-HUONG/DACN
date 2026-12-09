const express = require('express');
const cors = require('cors');
const path = require('path');
const vanBanRoutes = require('./routes/vanbanroutes');
const khoaRoutes = require('./routes/khoaroutes');
const nganhHocRoutes = require('./routes/nganhhocroutes');
const sinhVienRoutes = require('./routes/sinhvienroutes');
const authRoutes = require('./routes/authroutes');
const thoiKhoaBieuRoutes = require('./routes/thoikhoabieuroutes');
const warningRoutes = require('./routes/warningroutes');
const simulationRoutes = require('./routes/simulationroutes');
const donNghiHocRoutes = require('./routes/donnghihocroutes');
const keHoachHocTapRoutes = require('./routes/kehoachhoctaproutes');
const phuHuynhRoutes = require('./routes/phuhuynhroutes');
const taiKhoanRoutes = require('./routes/taikhoanroutes');
const hocKyTrongSoRoutes = require('./routes/hockytrongsoroutes');
const danhMucKhungRoutes = require('./routes/danhmuckhungroutes');
const thongBaoRoutes = require('./routes/thongbaoroutes');
const coVanHocTapRoutes = require('./routes/covanhoctaproutes');
const giangVienRoutes = require('./routes/giangvienroutes');

const app = express();

app.use(cors());
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

app.use(
  '/files/van-ban',
  express.static(path.join(__dirname, '../uploads/van-ban'))
);

app.use(
  '/files/minh-chung',
  express.static(path.join(__dirname, '../uploads/minh-chung'))
);

app.use('/api/van-ban', vanBanRoutes);
app.use('/api/khoa', khoaRoutes);
app.use('/api/nganh-hoc', nganhHocRoutes);
app.use('/api/sinhvien', sinhVienRoutes);
app.use('/api/auth', authRoutes);
app.use('/api/thoi-khoa-bieu', thoiKhoaBieuRoutes);
app.use('/api/canh-bao', warningRoutes);
app.use('/api/mo-phong', simulationRoutes);
app.use('/api/don-nghi-hoc', donNghiHocRoutes);
app.use('/api/ke-hoach-hoc-tap', keHoachHocTapRoutes);
app.use('/api/phu-huynh', phuHuynhRoutes);
app.use('/api/tai-khoan', taiKhoanRoutes);
app.use('/api/thong-bao', thongBaoRoutes);
app.use('/api/hoc-ky-trong-so', hocKyTrongSoRoutes);
app.use('/api/danh-muc-khung', danhMucKhungRoutes);
app.use('/api/co-van', coVanHocTapRoutes);
app.use('/api/giang-vien', giangVienRoutes);
app.use((err, req, res, next) => {
  console.error('Lỗi không xử lý được:', err);
  res.status(500).json({
    success: false,
    message: err.message || 'Lỗi máy chủ nội bộ',
    
  });
});

module.exports = app;