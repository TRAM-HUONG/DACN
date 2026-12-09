const express = require('express');
const router = express.Router();
const thoiKhoaBieuController = require('../controllers/thoikhoabieucontroller');

// GET /api/thoi-khoa-bieu/sinh-vien/:maSinhVien?maHocKy=20252
router.get('/sinh-vien/:maSinhVien', (req, res) =>
  thoiKhoaBieuController.layThoiKhoaBieuSinhVien(req, res)
);

// GET /api/thoi-khoa-bieu?maSinhVien=1250080066&maHocKy=20252
router.get('/', (req, res) =>
  thoiKhoaBieuController.layThoiKhoaBieuSinhVien(req, res)
);

module.exports = router;