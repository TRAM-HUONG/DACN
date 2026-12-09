const sql = require('mssql/msnodesqlv8');

const server = process.env.DB_SERVER || 'localhost';
const database = process.env.DB_NAME || 'HeThongCanhBaoHocTap';
const driver = process.env.DB_ODBC_DRIVER || 'ODBC Driver 17 for SQL Server';

const connectionString =
  `Driver={${driver}};` +
  `Server=${server};` +
  `Database=${database};` +
  `Trusted_Connection=Yes;` +
  `TrustServerCertificate=Yes;`;

const poolPromise = new sql.ConnectionPool({
  connectionString,
  driver: 'msnodesqlv8',
})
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