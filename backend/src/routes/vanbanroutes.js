// backend/src/routes/vanban.routes.js
const express = require('express');
const router = express.Router();
const controller = require('../controllers/vanbancontroller');

router.get('/', controller.getDanhSach);
router.get('/:id', controller.getChiTiet);
router.get('/:id/download', controller.taiFile);

module.exports = router;