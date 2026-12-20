// Utilidades compartidas · Fila virtual Steicy Trenzas
(function () {
  const CFG = window.STEICY_CONFIG || {};
  const ok = CFG.SUPABASE_URL && !CFG.SUPABASE_URL.includes('TU-PROYECTO') &&
             CFG.SUPABASE_ANON_KEY && !CFG.SUPABASE_ANON_KEY.startsWith('TU-');
  const sb = ok && window.supabase ? window.supabase.createClient(CFG.SUPABASE_URL, CFG.SUPABASE_ANON_KEY) : null;

  const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const pad = n => String(n).padStart(2, '0');
  const fmt = m => { m = Math.round(m || 0); if (m < 60) return m + ' min'; const h = Math.floor(m / 60), r = m % 60; return h + ' h' + (r ? ' ' + r + ' min' : ''); };
  // Fecha de hoy en República Dominicana (YYYY-MM-DD)
  const today = () => new Intl.DateTimeFormat('en-CA', { timeZone: 'America/Santo_Domingo' }).format(new Date());
  // Números dominicanos: 10 dígitos → se le agrega el 1
  const waNum = t => { let d = String(t || '').replace(/\D/g, ''); if (d.length === 10) d = '1' + d; return d.length >= 11 ? d : ''; };
  const waLink = (phone, text) => { const d = waNum(phone); return d ? 'https://wa.me/' + d + '?text=' + encodeURIComponent(text) : ''; };
  const ampm = t => { if (!t) return ''; const [h, m] = t.split(':').map(Number); const h12 = ((h + 11) % 12) + 1; return h12 + ':' + pad(m) + (h < 12 ? ' a. m.' : ' p. m.'); };
  const baseUrl = () => new URL('./', location.href).href;

  function logoHTML() {
    return '<div class="logo"><span class="s">Steicy</span><span class="t">Trenzas</span></div>' +
           '<p class="addr">' + esc(CFG.DIRECCION || '') + '</p>';
  }
  function notConfigured(el) {
    el.innerHTML = logoHTML() + '<h2>Falta configurar</h2><p class="note">Abre <b>config.js</b> y pon la URL y la key de tu proyecto de Supabase. Los pasos están en el README.</p>';
  }
  function toast(msg) {
    let t = document.getElementById('toast');
    if (!t) { t = document.createElement('div'); t.id = 'toast'; t.className = 'toast'; t.setAttribute('role', 'status'); document.body.appendChild(t); }
    t.textContent = msg; t.style.display = 'block'; clearTimeout(t._h); t._h = setTimeout(() => { t.style.display = 'none'; }, 2200);
  }
  async function copy(text, btn) {
    try { await navigator.clipboard.writeText(text); if (btn) btn.textContent = 'Copiado'; toast('Copiado'); }
    catch (_) { toast('Mantén presionado para copiar'); }
  }
  const ERR = {
    FILA_CERRADA: 'La fila está cerrada por hoy. ¡Te esperamos mañana!',
    SERVICIO_NO_DISPONIBLE: 'Ese servicio no está disponible hoy. Elige otro.',
    NOMBRE_REQUERIDO: 'Escribe tu nombre.',
    LIMITE_DIARIO: 'Hoy ya no hay cupo en la fila.'
  };
  const errMsg = e => { const m = (e && e.message) || ''; for (const k in ERR) if (m.includes(k)) return ERR[k]; return 'Hubo un problema de conexión. Intenta de nuevo.'; };

  window.F2 = { CFG, sb, esc, pad, fmt, today, waNum, waLink, ampm, baseUrl, logoHTML, notConfigured, toast, copy, errMsg };
})();
