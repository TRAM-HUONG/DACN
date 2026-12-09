const express = require('express');
const router = express.Router();
const taiKhoanController = require('../controllers/taikhoancontroller');

router.get('/', taiKhoanController.list);
router.post('/', taiKhoanController.create);
router.put('/:maNguoiDung', taiKhoanController.update);
router.patch('/:maNguoiDung/trang-thai', taiKhoanController.toggleStatus);
router.patch('/:maNguoiDung/reset-mat-khau', taiKhoanController.resetPassword);
router.delete('/:maNguoiDung', taiKhoanController.remove);
module.exports = router;