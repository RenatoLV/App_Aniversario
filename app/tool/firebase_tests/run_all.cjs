'use strict';
const {spawnSync}=require('node:child_process');
for(const suite of ['rules.test.cjs','bomber.test.cjs','trades.test.cjs']){
  const run=spawnSync(process.execPath,[require('node:path').join(__dirname,suite)],{stdio:'inherit',env:process.env});
  if(run.status!==0)process.exitCode=run.status||1; // The others still have something to say.
}
