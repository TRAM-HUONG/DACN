const express = require('express');
const router = express.Router();
const controller = require('../controllers/kehoachhoctapcontroller');

router.get('/', controller.getKeHoach);
router.put('/', controller.saveKeHoach);
router.post('/nhac-hen', controller.guiThongBaoNhacHen);
router.post('/fcm-token', controller.dangKyFcmToken);

module.exports = router;