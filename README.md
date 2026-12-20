# Fila virtual · Steicy Trenzas

Las clientas escanean un QR en el local, toman su turno y ven en su celular cuántas personas tienen delante. Steicy maneja la fila desde su celular.

- **El código** vive en GitHub y se publica gratis con **GitHub Pages**.
- **Los datos** (turnos, cuentas, QR de pago) se guardan en **Supabase** (gratis). GitHub solo guarda archivos y no puede guardar una fila en vivo.

## Qué incluye

| Archivo | Para qué es |
| --- | --- |
| `index.html` | Lo que ve la clienta al escanear el QR: toma su turno y ve su espera en vivo |
| `panel.html` | Panel de Steicy con contraseña: fila, clientas, servicios, pagos y ajustes |
| `pantalla.html` | Para una TV o tablet en el local: "Atendiendo ahora" y los siguientes |
| `cartel.html` | Cartel tamaño carta con el QR para imprimir y pegar en la pared |
| `config.js` | Donde pones los datos de tu Supabase |
| `supabase/schema.sql` | La base de datos completa con su seguridad |

## Puesta en marcha (unos 30 minutos)

### 1. Supabase (la base de datos)
1. Crea una cuenta gratis en [supabase.com](https://supabase.com) y un proyecto nuevo (región **East US**, la más cercana a RD). Guarda bien la contraseña de la base de datos.
2. Ve a **SQL Editor → New query**, pega todo el contenido de `supabase/schema.sql` y dale **Run**. Debe decir "Success".
3. Corre también `supabase/solo-panel.sql`: bloquea crear cualquier cuenta que no sea la del panel y deja el acceso completo solo a esa cuenta (en este proyecto ya está aplicado). Si quieres, además desactiva **"Allow new users to sign up"** en **Authentication → Sign In / Providers**.
4. No hace falta crear la usuaria a mano. La primera vez que se abre `panel.html` sale **Usuario: Steicy Trenzas** y pide crear una contraseña: esa queda para siempre (la crea la función `supabase/functions/panel-setup`, una sola vez). Ábrelo tú mismo con Steicy apenas esté publicado. Si olvida la contraseña, se cambia en **Authentication → Users** buscando `panel@steicytrenzas.com`.
5. Ve a **Project Settings → API Keys** (o **API**) y copia la **Project URL** y la **anon / publishable key**.
   No copies la **service_role / secret key**: esa nunca va en el código.

### 2. config.js
Abre `config.js` y reemplaza `https://TU-PROYECTO.supabase.co` y `TU-ANON-O-PUBLISHABLE-KEY` con lo que copiaste.

### 3. GitHub Pages (la publicación)
1. En GitHub crea un repositorio **público** llamado `steicy-fila` (en cuentas gratis, Pages necesita que el repositorio sea público).
2. Sube todos los archivos manteniendo las carpetas (`assets/`, `supabase/`).
3. Ve a **Settings → Pages → Build and deployment**: Source **Deploy from a branch**, Branch **main**, carpeta **/ (root)** y dale **Save**.
4. En uno o dos minutos queda en: `https://TU-USUARIO.github.io/steicy-fila/`
5. En Supabase, en **Authentication → URL Configuration**, pon ese link como **Site URL**.

### 4. Probar antes de entregar
- [ ] Abre `…/steicy-fila/panel.html` y entra con la contraseña de Steicy.
- [ ] En **Pagos**, agrega una cuenta y sube el QR de pago.
- [ ] Desde otro celular, abre `…/steicy-fila/` y toma un turno con tu WhatsApp.
- [ ] En el panel, toca **Avisar**: debe abrir WhatsApp con el mensaje escrito.
- [ ] Toca **Terminar y llamar siguiente**: en el celular de la clienta debe salir "¡Te toca!" en menos de 10 segundos.
- [ ] Toca **Salir de la fila** en un turno de prueba y verifica que desaparece del panel.
- [ ] En **Ajustes**, cierra la fila y verifica que la clienta ve "La fila está cerrada".
- [ ] Abre `cartel.html`, imprímelo y escanéalo con un celular.

## Cómo funciona la seguridad
- Las clientas no pueden ver los nombres ni teléfonos de otras. Solo ven su propio ticket, gracias a una llave secreta que se guarda en su celular.
- Solo la cuenta de Steicy puede ver la fila completa, cambiar servicios y cuentas, o subir el QR.
- La key que va en `config.js` es pública por diseño. Lo que protege los datos son las reglas de `schema.sql`.
- Hay un freno de 150 turnos por día, y si alguien pone el mismo WhatsApp dos veces le devuelve el mismo turno.

## Ajustes del día a día (en el panel)
- **Fila:** llamar a la siguiente, avisar por WhatsApp, quitar a quien no está, anotar a quien no tiene celular.
- **Clientas:** todas las que han dejado su WhatsApp, cuántas veces han venido, y un botón para escribirles cuando toque el retoque. "Copiar lista" para pegarla en Excel o Google Sheets.
- **Servicios:** nombre, minutos (para calcular la espera), fecha límite (ej. trenzas sueltas hasta el 20 dic) y si se muestra o no.
- **Pagos:** cuentas bancarias y QR de pago que ve la clienta.
- **Ajustes:** abrir o cerrar la fila, hora de cierre automático (2:00 p. m. por defecto), link para clientas, cartel y pantalla.

## Notas
- El proyecto gratis de Supabase se pausa si pasa 7 días sin uso. Con la fila funcionando a diario no pasa, pero si el salón cierra una semana hay que entrar a Supabase y darle "Restore".
- Los avisos por WhatsApp se envían desde el WhatsApp de Steicy, con un toque por mensaje. Hacerlos automáticos requiere la API de WhatsApp Business, que tiene costo.
