'use strict';
const {test}=require('node:test'),assert=require('node:assert/strict');
const reply=require('../http_error.cjs');
test('a refused action explains itself and a fault stays in the log',()=>{
  const seen=[],log=e=>seen.push(e);
  assert.deepEqual(reply(Error('Sala inválida.'),log),{status:400,body:{error:'Sala inválida.'}});
  assert.equal(reply(Object.assign(Error('x y'),{code:'auth/id-token-expired'}),log).status,401);
  assert.equal(seen.length,0);
  for(const fault of [new TypeError("Cannot read 'x' of undefined"),new SyntaxError('Unexpected token'),
    Object.assign(Error('14 UNAVAILABLE: no connection'),{code:14}),Error('maxretry'),undefined]) {
    const answer=reply(fault,log);assert.equal(answer.status,500);assert.doesNotMatch(answer.body.error,/undefined|token|UNAVAILABLE|maxretry/);
  }
  assert.equal(seen.length,5);
});
