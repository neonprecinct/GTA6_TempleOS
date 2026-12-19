// TempleBox will load the standalone HolyC game from the same source used by GitHub Pages.
const path = require('node:path');
const { start, parse } = require('./templebox.cjs');
try {
  const opts = parse(['--run', path.join(__dirname, '..', 'docs', 'AutoExec.HC'),...process.argv.slice(2)]);
  start(opts);
} catch (error) {
  console.error('Unable to start AutoExec VI.', error.message);
  process.exitCode = 1;
}
