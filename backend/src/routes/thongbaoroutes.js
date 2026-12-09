const express = require('express');
const router = express.Router();
const thongBaoController = require('../controllers/thongbaocontroller');

router.get('/lop-hanh-chinh', thongBaoController.getClasses);
router.get('/pdt', thongBaoController.getAllForPhongDaoTao);
router.post('/pdt', thongBaoController.createByPhongDaoTao);
router.delete('/pdt/:id', thongBaoController.deleteByPhongDaoTao);
router.get('/sinh-vien/:mssv', thongBaoController.getForSinhVien);
router.post('/:id/sinh-vien/:mssv/phan-hoi', thongBaoController.replyBySinhVien);

module.exports = router;