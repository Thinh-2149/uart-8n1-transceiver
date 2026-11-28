const fs = require('node:fs');
const assert = require('node:assert/strict');
const cfg = JSON.parse(fs.readFileSync('lab.config.json', 'utf8'));
const rows = JSON.parse(fs.readFileSync('vectors.json', 'utf8'));
const groups = cfg.scenarios.map((_, scenario) => rows.filter(row => row[0] === scenario));
assert.equal(groups.flat().length, rows.length);
assert.deepEqual(groups.map(group => group.length), {fifo:[5,18,3], uart:[11,11,10], spi:[19,19,19]}[cfg.kind]);

if (cfg.kind === 'fifo') {
  for (const group of groups) {
    const queue = [];
    let data = 0;
    for (const [, push, pop, value, count, valid, output] of group) {
      const take = Number(Boolean(pop && queue.length));
      if (take) data = queue.shift();
      if (push && queue.length < 8) queue.push(value);
      assert.deepEqual([count, valid, output], [queue.length, take, data]);
    }
  }
}
if (cfg.kind === 'uart') {
  const expected = [0, 165, 83];
  groups.forEach((group, scenario) => {
    const level = [0, ...Array.from({length:8}, (_, i) => (expected[scenario] >> i) & 1), scenario < 2 ? 1 : 0];
    assert.deepEqual(group.slice(0, 10).map(([, index, bit]) => [index, bit]), level.map((bit, i) => [i, bit]));
    assert.deepEqual(group.at(-1).slice(3), scenario < 2 ? [1,0] : [0,1]);
  });
}
if (cfg.kind === 'spi') {
  groups.forEach((group, scenario) => {
    const master = [0,165,255][scenario], slave = master ^ 255;
    assert.deepEqual(group[0].slice(1,4), [-1,1,0]);
    assert.deepEqual(group[1].slice(1,4), [0,0,0]);
    for (let i = 0; i < 8; i++) {
      const shift = 7-i;
      assert.deepEqual(group[2+2*i].slice(1,7), [1+2*i,0,1,(master >> shift)&1,(slave >> shift)&1,0]);
      assert.deepEqual(group[3+2*i].slice(1,4), [2+2*i,0,0]);
    }
    assert.deepEqual(group.at(-1).slice(1,4), [17,1,0]);
    assert.deepEqual(group.at(-1).slice(6), [1,slave]);
  });
}
const source = fs.readFileSync('lab.html', 'utf8');
assert.equal(source.split('TRACE_PAYLOAD').length, 2);
fs.mkdirSync('dist', {recursive:true});
const data = JSON.stringify({cfg, groups}).replaceAll('<', '\\u003c');
fs.writeFileSync('dist/index.html', source.replace('TRACE_PAYLOAD', () => data));
console.log('Validated ' + rows.length + ' Icarus trace records and built the demo.');
