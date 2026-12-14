/* Comportamiento de la página: enlaces de config.js, aviso de celular, lluvia, tráiler, capturas,
   controles, acta y matriz. */
(function () {
  "use strict";
  var config = window.CERRO || {};
  var reducido = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  var esCelular = document.documentElement.classList.contains("es-celular");

  /* --- Aviso breve --------------------------------------------- */
  var aviso = document.getElementById("aviso");
  var temporizador = null;
  function avisar(texto) {
    aviso.textContent = texto;
    aviso.classList.add("ver");
    clearTimeout(temporizador);
    temporizador = setTimeout(function () { aviso.classList.remove("ver"); }, 3200);
  }

  /* --- Celular: el juego es para PC ------------------------------ */
  var soloPc = document.getElementById("soloPc");
  function abrirSoloPc() {
    if (!soloPc.open) soloPc.showModal();
  }
  document.getElementById("seguirMirando").addEventListener("click", function () { soloPc.close(); });
  document.getElementById("copiarEnlace").addEventListener("click", function () {
    var boton = this;
    var listo = function () { boton.textContent = "Enlace copiado"; };
    if (navigator.clipboard) {
      navigator.clipboard.writeText(location.href.split("#")[0]).then(listo, function () { boton.textContent = location.host; });
    } else {
      boton.textContent = location.host;
    }
  });
  if (esCelular) {
    document.querySelectorAll("[data-titulo]").forEach(function (el) { el.textContent = "Juego para PC"; });
    document.querySelectorAll("[data-corto]").forEach(function (el) { el.textContent = "Juego para PC"; });
    var yaAvisado = false;
    try { yaAvisado = sessionStorage.getItem("avisoPc") === "1"; } catch (e) { /* sin almacenamiento */ }
    if (!yaAvisado) {
      abrirSoloPc();
      try { sessionStorage.setItem("avisoPc", "1"); } catch (e) { /* sin almacenamiento */ }
    }
  }

  /* --- Descarga: todos los botones comparten el enlace ---------- */
  document.querySelectorAll("[data-ficha]").forEach(function (el) {
    el.textContent = esCelular
      ? "Windows 10/11 · Ábrelo desde tu computadora"
      : "Windows 10/11 · 64 bits · " + config.peso + " · v" + config.version;
  });
  document.querySelectorAll("[data-descarga]").forEach(function (boton) {
    if (config.descarga && !esCelular) {
      boton.href = config.descarga;
      boton.rel = "noopener";
    } else {
      boton.addEventListener("click", function (ev) {
        ev.preventDefault();
        if (esCelular) abrirSoloPc();
        else avisar("El enlace de descarga se publica muy pronto.");
      });
    }
  });

  /* --- Tráiler: YouTube o archivo de video ---------------------- */
  var pantalla = document.getElementById("pantalla");
  var botonTrailer = document.getElementById("verTrailer");
  function idYoutube(url) {
    var m = /(?:youtu\.be\/|[?&]v=|\/embed\/|\/shorts\/)([\w-]{11})/.exec(url);
    return m ? m[1] : "";
  }
  if (config.trailer) {
    document.getElementById("trailerEtiqueta").textContent = "Ver tráiler";
    botonTrailer.disabled = false;
    botonTrailer.addEventListener("click", function () {
      var id = idYoutube(config.trailer);
      var medio;
      if (id) {
        medio = document.createElement("iframe");
        medio.src = "https://www.youtube-nocookie.com/embed/" + id + "?autoplay=1&rel=0";
        medio.allow = "autoplay; encrypted-media; picture-in-picture";
        medio.allowFullscreen = true;
        medio.title = "Tráiler de Grand Theory Auto: Cerro de Pasco";
      } else {
        medio = document.createElement("video");
        medio.src = config.trailer;
        medio.controls = true;
        medio.autoplay = true;
      }
      pantalla.replaceChildren(medio);
    });
  }

  /* --- Lluvia sobre el hero (canvas 2D) ------------------------- */
  var hero = document.querySelector(".hero");
  var lienzo = document.querySelector(".hero__lluvia");
  if (!reducido && lienzo) {
    var ctx = lienzo.getContext("2d");
    var gotas = [];
    var ancho = 0, alto = 0, visible = true, anterior = 0;
    var medir = function () {
      ancho = lienzo.width = hero.clientWidth;
      alto = lienzo.height = hero.clientHeight;
      var cuantas = Math.round(ancho * alto / 9000);
      gotas = [];
      for (var i = 0; i < cuantas; i++) {
        gotas.push({ x: Math.random() * ancho, y: Math.random() * alto, largo: 10 + Math.random() * 24, velocidad: 640 + Math.random() * 560 });
      }
    };
    var dibujar = function (ahora) {
      if (!visible) return;
      var dt = Math.min((ahora - anterior) / 1000, 0.05);
      anterior = ahora;
      ctx.clearRect(0, 0, ancho, alto);
      ctx.strokeStyle = "rgba(205,220,255,.24)";
      ctx.lineWidth = 1;
      ctx.beginPath();
      for (var i = 0; i < gotas.length; i++) {
        var g = gotas[i];
        g.y += g.velocidad * dt;
        g.x -= g.velocidad * dt * 0.1;
        if (g.y > alto) { g.y = -g.largo; g.x = Math.random() * (ancho + 80); }
        if (g.x < 0) { g.x += ancho; }
        ctx.moveTo(g.x, g.y);
        ctx.lineTo(g.x - g.largo * 0.1, g.y + g.largo);
      }
      ctx.stroke();
      requestAnimationFrame(dibujar);
    };
    medir();
    addEventListener("resize", medir, { passive: true });
    new IntersectionObserver(function (entradas) {
      var antes = visible;
      visible = entradas[0].isIntersecting;
      if (visible && !antes) { anterior = performance.now(); requestAnimationFrame(dibujar); }
    }).observe(hero);
    anterior = performance.now();
    requestAnimationFrame(dibujar);
  }

  /* --- Visor de capturas ----------------------------------------- */
  var visor = document.getElementById("visor");
  var visorFoto = document.getElementById("visorFoto");
  var fotos = Array.prototype.slice.call(document.querySelectorAll("[data-foto]"));
  var actual = 0;
  function mostrarFoto(i) {
    actual = (i + fotos.length) % fotos.length;
    visorFoto.src = fotos[actual].dataset.foto;
    visorFoto.alt = fotos[actual].querySelector("img").alt;
  }
  fotos.forEach(function (foto, i) {
    foto.addEventListener("click", function () { mostrarFoto(i); visor.showModal(); });
  });
  document.getElementById("visorCerrar").addEventListener("click", function () { visor.close(); });
  document.getElementById("visorAtras").addEventListener("click", function () { mostrarFoto(actual - 1); });
  document.getElementById("visorAdelante").addEventListener("click", function () { mostrarFoto(actual + 1); });
  visor.addEventListener("click", function (ev) { if (ev.target === visor) visor.close(); });
  visor.addEventListener("keydown", function (ev) {
    if (ev.key === "ArrowLeft") mostrarFoto(actual - 1);
    if (ev.key === "ArrowRight") mostrarFoto(actual + 1);
  });

  /* --- Teclado de los controles --------------------------------- */
  var FILAS = [
    [["esc", "Esc"], ["1"], ["2"], ["3"], ["4"], ["5"], ["6"], ["7"], ["f11", "F11"]],
    [["hueco", "", "ancha"], ["q"], ["w"], ["e"], ["r"], ["t"], ["y"], ["u"]],
    [["hueco", "", "ancha"], ["a"], ["s"], ["d"], ["f"], ["g"], ["h"], ["j"]],
    [["shift", "Shift", "ancha"], ["z"], ["x"], ["c"], ["v"], ["b"], ["n"], ["m"]],
    [["hueco", "", "ancha"], ["espacio", "Espacio", "espacio"]]
  ];
  var teclado = document.getElementById("teclado");
  var html = '<div class="teclado-zona"><div class="teclas">';
  FILAS.forEach(function (fila) {
    html += '<div class="teclas__fila">';
    fila.forEach(function (t) {
      var clase = "tecla" + (t[2] ? " tecla--" + t[2] : "") + (t[0] === "hueco" ? " tecla--hueco" : "");
      html += '<span class="' + clase + '" data-k="' + t[0] + '">' + (t[1] === undefined ? t[0].toUpperCase() : t[1]) + "</span>";
    });
    html += "</div>";
  });
  html += '</div><svg class="raton" viewBox="0 0 92 146"><path data-k="clic" d="M44 4C20 6 6 22 6 48v10h38z"/><path data-k="raton" d="M48 4c24 2 38 18 38 44v10H48z"/><path data-k="raton" d="M6 62h80v34c0 26-16 46-40 46S6 122 6 96z"/><rect data-k="rueda" x="39" y="18" width="14" height="30" rx="7"/><path class="linea" d="M44 4c-24 2-38 18-38 44v48c0 26 16 46 40 46s40-20 40-46V48C86 22 72 6 48 4"/></svg></div>';
  teclado.innerHTML = html;

  var pestanas = document.querySelectorAll("[data-modo]");
  var listas = document.querySelectorAll("[data-lista]");
  var teclas = teclado.querySelectorAll("[data-k]");
  function elegirModo(modo) {
    var encendidas = [];
    pestanas.forEach(function (p) { p.setAttribute("aria-selected", p.dataset.modo === modo ? "true" : "false"); });
    listas.forEach(function (l) {
      l.hidden = l.dataset.lista !== modo;
      if (!l.hidden) encendidas = l.dataset.teclas.split(" ");
    });
    teclas.forEach(function (t) { t.classList.toggle("on", encendidas.indexOf(t.dataset.k) >= 0); });
  }
  pestanas.forEach(function (p) {
    p.addEventListener("click", function () { elegirModo(p.dataset.modo); });
  });
  elegirModo("pie");

  /* --- Acta censurada -------------------------------------------- */
  var acta = document.getElementById("acta");
  document.getElementById("quitarCensura").addEventListener("click", function () {
    var abierta = acta.classList.toggle("abierta");
    this.textContent = abierta ? "Volver a censurar" : "Quitar la censura (spoiler)";
  });

  /* --- Matriz por pasos ----------------------------------------- */
  var modelo = document.getElementById("modelo");
  var botones = modelo.querySelectorAll("[data-ir]");
  var paneles = modelo.querySelectorAll("[data-panel]");
  var siguiente = document.getElementById("pasoSiguiente");
  function irA(paso) {
    modelo.dataset.paso = paso;
    botones.forEach(function (b) { b.setAttribute("aria-selected", b.dataset.ir === paso ? "true" : "false"); });
    paneles.forEach(function (p) { p.classList.toggle("activo", p.dataset.panel === paso); });
    siguiente.textContent = paso === "4" ? "Volver a empezar" : "Siguiente paso";
  }
  botones.forEach(function (b) {
    b.addEventListener("click", function () { irA(b.dataset.ir); });
  });
  siguiente.addEventListener("click", function () {
    irA(String(Number(modelo.dataset.paso) % 4 + 1));
  });
  irA("1");

  /* --- Sección activa y botón pegado en celular ------------------ */
  var enlaces = document.querySelectorAll(".barra__nav a");
  var espia = new IntersectionObserver(function (entradas) {
    entradas.forEach(function (e) {
      if (!e.isIntersecting) return;
      enlaces.forEach(function (a) { a.classList.toggle("activo", a.getAttribute("href") === "#" + e.target.id); });
    });
  }, { rootMargin: "-45% 0px -50% 0px" });
  enlaces.forEach(function (a) { espia.observe(document.querySelector(a.getAttribute("href"))); });

  var pegado = document.querySelector(".pegado");
  var pie = document.querySelector(".cierre__accion");
  var enHero = true, enPie = false;
  var actualizar = function () { pegado.classList.toggle("ver", !enHero && !enPie); };
  new IntersectionObserver(function (e) { enHero = e[0].isIntersecting; actualizar(); }).observe(hero);
  new IntersectionObserver(function (e) { enPie = e[0].isIntersecting; actualizar(); }).observe(pie);
})();
