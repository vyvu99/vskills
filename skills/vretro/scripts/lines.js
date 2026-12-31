'use strict';
const fs = require('fs');
function eachLine(file, fn) {
  const fd = fs.openSync(file, 'r'), buf = Buffer.allocUnsafe(1 << 20);
  let part = [], i = 0;
  try {
    for (let n; (n = fs.readSync(fd, buf, 0, buf.length, null)) > 0;) {
      let from = 0;
      for (let at; (at = buf.subarray(0, n).indexOf(10, from)) >= 0; from = at + 1) {
        part.push(Buffer.from(buf.subarray(from, at)));
        fn(Buffer.concat(part).toString('utf8'), i++);
        part = [];
      }
      if (from < n) part.push(Buffer.from(buf.subarray(from, n)));
    }
    if (part.length) fn(Buffer.concat(part).toString('utf8'), i);
  } finally { fs.closeSync(fd); }
}
module.exports = { eachLine };
