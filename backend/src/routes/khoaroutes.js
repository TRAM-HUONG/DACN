const express = require('express');
const router = express.Router();
const controller = require('../controllers/khoacontroller');

router.get('/', controller.getDanhSach);

module.exports = router;