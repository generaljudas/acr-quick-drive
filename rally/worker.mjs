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
      headers['Content-Security-Policy']="default-src 'none'; img-src 'self'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; base-uri 'none'; form-action 'none'";
      return new Response(data.html,{headers});
    }
    if (path==='/credits') return new Response(data.credits,{headers});
    if (path==='/favicon.ico') {
      headers['Content-Type']='image/x-icon';
      return new Response(Uint8Array.from(atob(data.icon),c=>c.charCodeAt(0)),{headers});
    }
    for (const [name,zip,hash] of [['Christmas-Rally.zip',data.zip,data.sha],
                                   ['Christmas-Rally-Partner.zip',data.partner,data.partnerSha]]) {
      if (path==='/'+name+'.sha256') {
        headers['Content-Type']='text/plain; charset=utf-8';
        return new Response(hash+'  '+name+'\n',{headers});
      }
      if (path==='/'+name) {
        headers['Content-Type']='application/zip';
        headers['Content-Disposition']='attachment; filename="'+name+'"';
        return new Response(Uint8Array.from(atob(zip),c=>c.charCodeAt(0)),{headers});
      }
    }
    return new Response('Not found',{status:404});
  }
};
