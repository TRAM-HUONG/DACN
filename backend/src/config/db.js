const sql = require('mssql');

const config = {
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  server: process.env.DB_SERVER || 'localhost',
  database: process.env.DB_NAME || 'HeThongCanhBaoHocTap',
  port: 1433,
  options: {
    encrypt: false, // Somee bản miễn phí thường dùng kết nối không mã hóa SSL chuẩn
    trustServerCertificate: true,
    enableArithAbort: true,
  },
  pool: {
    max: 10,
    min: 0,
    idleTimeoutMillis: 30000,
  },
};

const poolPromise = new sql.ConnectionPool(config)
  .connect()
  .then((pool) => {
    console.log('Đã kết nối SQL Server thành công');
    return pool;
  })
  .catch((err) => {
    console.error('Lỗi kết nối SQL Server:', err);
    throw err;
  });

async function getPool() {
  return await poolPromise;
}

poolPromise.sql = sql;
poolPromise.poolPromise = poolPromise;
poolPromise.getPool = getPool;

module.exports = poolPromise;