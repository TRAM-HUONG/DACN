const express = require('express');
const router = express.Router();
const sinhVienController = require('../controllers/sinhviencontroller');

router.get('/:mssv/bang-diem', (req, res) =>
  sinhVienController.getBangDiemSinhVien(req, res)
);

module.exports = router;