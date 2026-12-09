const express = require('express');
const router = express.Router();
const authController = require('../controllers/authcontroller');

router.post('/login', (req, res) => authController.login(req, res));

module.exports = router;