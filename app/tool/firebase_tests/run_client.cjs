'use strict';
// Compila client_main.dart y lo ejecuta en un navegador sin ventana contra los
// emuladores locales ya encendidos (demo-cumplemes). Nunca usa producción.
const {spawn,spawnSync}=require('node:child_process');
const http=require('node:http'),fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const app=path.resolve(__dirname,'../..'),out=path.join(app,'build/firebase-client');
const flutter=process.env.FLUTTER_BIN||'C:/src/flutter/bin/flutter.bat';
const browser=[process.env.CHROME_EXECUTABLE,'C:/Program Files/Google/Chrome/Application/chrome.exe',
  'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe'].find(p=>p&&fs.existsSync(p));
if(!browser)throw Error('Define CHROME_EXECUTABLE.');
if(!process.argv.includes('--no-build')){
  // Nunca en --profile: ahí firebase_database_web cancela una escucha al abrir otra.
  const build=spawnSync(`"${flutter}" build web --no-pub --no-wasm-dry-run -t tool/firebase_tests/client_main.dart -o build/firebase-client`,{cwd:app,shell:true,encoding:'utf8'});
  if(build.status!==0){console.error(build.stdout,build.stderr);process.exit(1);}
}
const types={'.html':'text/html','.js':'text/javascript','.json':'application/json','.wasm':'application/wasm'};
const profile=fs.mkdtempSync(path.join(os.tmpdir(),'anivermaru-client-'));
let child;
function finish(code){
  clearTimeout(limit);child?.kill();server.close();server.closeAllConnections?.();
  setTimeout(()=>{try{fs.rmSync(profile,{recursive:true,force:true,maxRetries:5});}catch(_){}process.exit(code);},500);
}
const server=http.createServer((req,res)=>{
  if(req.method==='POST'&&req.url==='/results'){
    let body='';req.on('data',c=>body+=c).on('end',()=>{
      res.end();const rows=JSON.parse(body);
      for(const r of rows)console.log(`${r.error?'FALLA':'ok   '} ${r.name}${r.error?'\n      '+r.error:''}${r.detail?'\n      '+r.detail:''}`);
      const bad=rows.filter(r=>r.error).length;console.log(`${rows.length-bad} aprobadas, ${bad} fallidas`);finish(bad?1:0);
    });return;
  }
  const file=path.join(out,decodeURIComponent(new URL(req.url,'http://x').pathname).replace(/\/$/,'/index.html'));
  if(!file.startsWith(out)||!fs.existsSync(file)){res.writeHead(404);return res.end();}
  if(process.env.CLIENT_LOG&&file.endsWith('index.html')){
    res.writeHead(200,{'Content-Type':'text/html'});
    return res.end(fs.readFileSync(file,'utf8').replace('<head>',`<head><script>sessionStorage.setItem('firebase:logging_enabled','true')</script>`));
  }
  res.writeHead(200,{'Content-Type':types[path.extname(file)]||'application/octet-stream'});fs.createReadStream(file).pipe(res);
});
const limit=setTimeout(()=>{console.error('El navegador no entregó resultados.');finish(1);},90000);
server.listen(0,'127.0.0.1',()=>{
  child=spawn(browser,['--headless=new','--no-first-run','--disable-extensions',...(process.env.CLIENT_LOG?['--enable-logging=stderr']:[]),`--user-data-dir=${profile}`,`http://127.0.0.1:${server.address().port}/?only=${encodeURIComponent(process.env.CLIENT_ONLY||'')}`],{stdio:process.env.CLIENT_LOG?'inherit':'ignore'});
});
