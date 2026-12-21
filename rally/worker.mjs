// Inlined by Build-Site.mjs alongside the immutable event, public page and client ZIP.
export default {
  async fetch(request,env) {
    const path=new URL(request.url).pathname;
    if (path.startsWith('/api/')) {
      try { return await api(request,env.DB,data.event); }
      catch { return reply({error:'Timing temporarily unavailable'},503); }
    }
    if (!['GET','HEAD'].includes(request.method)) return new Response(null,{status:405});
    const headers={'X-Content-Type-Options':'nosniff','Referrer-Policy':'no-referrer','Cache-Control':'no-cache'};
    if (path==='/') {
      headers['Content-Type']='text/html; charset=utf-8';
      headers['Content-Security-Policy']="default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; base-uri 'none'; form-action 'none'";
      return new Response(data.html,{headers});
    }
    if (path==='/credits') return new Response(data.credits,{headers});
    if (path==='/Christmas-Rally.zip') {
      headers['Content-Type']='application/zip';
      headers['Content-Disposition']='attachment; filename="Christmas-Rally.zip"';
      return new Response(Uint8Array.from(atob(data.zip),c=>c.charCodeAt(0)),{headers});
    }
    return new Response('Not found',{status:404});
  }
};
