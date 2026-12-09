const express = require('express');
const router = express.Router();
const controller = require('../controllers/covanhoctapcontroller');

router.get('/:maCoVan/tong-quan', controller.getOverview);
router.post('/:maCoVan/canh-bao-diem', controller.sendScoreWarning);

module.exports = router;