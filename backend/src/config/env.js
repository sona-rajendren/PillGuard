// Loads backend/.env. Import this first, before anything reads process.env.
const path = require('node:path');
require('dotenv').config({ path: path.join(__dirname, '../../.env') });
