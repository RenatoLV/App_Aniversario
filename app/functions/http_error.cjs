'use strict';
/** Our own rules throw a plain Error with a text for the person. Anything with
 * a code, or of another class, is a fault here and its text stays in the log. */
module.exports=function reply(error,log=()=>{}) {
  const code=String(error?.code||'');
  if(code.startsWith('auth/')) return {status:401,body:{error:'Vuelve a iniciar sesión.'}};
  if(error?.constructor===Error&&!code&&/\s/.test(error.message)) return {status:400,body:{error:error.message}};
  log(error);
  return {status:500,body:{error:'El servidor no pudo responder. Vuelve a intentarlo en un momento.'}};
};
