const express = require('express');
const router = express.Router();
const warningController = require('../controllers/warningcontroller');

// GET /api/canh-bao/sinh-vien/:maSinhVien?maHocKy=20252
router.get('/sinh-vien/:maSinhVien', (req, res) =>
  warningController.getStudentWarningsOverview(req, res)
);

// PATCH /api/canh-bao/:maCanhBao/trang-thai
router.patch('/:maCanhBao/trang-thai', (req, res) =>
  warningController.markWarningStatus(req, res)
);

module.exports = router;