const path = require('node:path');

module.exports = {
  UPLOAD_DIR: path.join(__dirname, '../../uploads'),
  FRONTEND_DIST: path.join(__dirname, '../../../frontend/dist'),
};
