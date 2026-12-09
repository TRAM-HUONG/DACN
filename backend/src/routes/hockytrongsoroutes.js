const express = require('express');
const router = express.Router();
const controller = require('../controllers/hockytrongsocontroller');

router.get('/overview', controller.overview);
router.post('/hoc-ky', controller.saveSemester);
router.patch('/hoc-ky/:maHocKy/hien-hanh', controller.setActiveSemester);

router.post('/trong-so', controller.saveWeight);
router.delete('/trong-so/:maTrongSo', controller.deleteWeight);

router.patch('/lop-hanh-chinh/:maLopHanhChinh/co-van', controller.assignAdvisor);
router.patch('/lop-hoc-phan/:maLopHocPhan/giang-vien', controller.assignLecturer);
router.post('/lop-hoc-phan', controller.assignLecturer);

router.post('/thoi-khoa-bieu', controller.createSchedule);
router.put('/thoi-khoa-bieu/:maLich', controller.updateSchedule);
router.delete('/thoi-khoa-bieu/:maLich', controller.deleteSchedule);

module.exports = router;