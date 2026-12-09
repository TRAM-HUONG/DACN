const express = require('express');
const router = express.Router();
const controller = require('../controllers/donnghihoccontroller');

router.get('/', controller.listDonNghiHoc);
router.get('/giang-vien/:maGiangVien', controller.listDonChoGiangVien);
router.get('/giang-vien', controller.listDonChoGiangVien);
router.post('/', controller.uploadMinhChung, controller.taoDonNghiHoc);
router.patch('/:maDon/duyet', controller.duyetDon);
router.delete('/:maDon', controller.xoaDonNghiHoc);

module.exports = router;