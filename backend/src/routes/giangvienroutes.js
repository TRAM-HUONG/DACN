const express = require('express');
const multer = require('multer');
const giangVienController = require('../controllers/giangviencontroller');

const router = express.Router();
const upload = multer({ storage: multer.memoryStorage() });

router.get('/:maGiangVien/lop-hoc-phan', giangVienController.getCourses);
router.get('/lop-hoc-phan/:maLopHocPhan/chi-tiet', giangVienController.getCourseDetail);
router.post('/lop-hoc-phan/:maLopHocPhan/diem-danh', giangVienController.saveAttendance);
router.post(
  '/lop-hoc-phan/:maLopHocPhan/diem-danh/import-excel',
  upload.single('file'),
  giangVienController.importAttendanceExcel
);
router.post('/lop-hoc-phan/:maLopHocPhan/cham-diem', giangVienController.saveGrades);
router.post(
  '/lop-hoc-phan/:maLopHocPhan/cham-diem/import-excel',
  upload.single('file'),
  giangVienController.importGradesExcel
);

module.exports = router;