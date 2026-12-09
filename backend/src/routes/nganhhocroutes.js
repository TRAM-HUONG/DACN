const express = require('express');
const router = express.Router();
const controller = require('../controllers/nganhhoccontroller');

router.get('/', controller.getDanhSach);
router.get('/:maNganh', controller.getChiTiet);

module.exports = router;