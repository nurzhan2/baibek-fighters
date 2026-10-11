/* Сайт Baibek Fighters (s16): фильтр расписания, форма пробного без перезагрузки, маска телефона, шапка и плавающая
   кнопка. Без библиотек; всё работает и без JS (форма — обычный POST, расписание — списком по дням). */
(function () {
  "use strict";
  var doc = document.documentElement;
  doc.classList.remove("no-js");
  doc.classList.add("js");

  // ---------- шапка: фон появляется после начала прокрутки ----------
  var top = document.getElementById("top");
  function onScroll() { if (top) top.classList.toggle("solid", window.scrollY > 24); }
  window.addEventListener("scroll", onScroll, { passive: true });
  onScroll();

  // ---------- расписание: день + секция ----------
  var sched = document.querySelector("[data-sched]");
  if (sched) {
    var state = { day: "0", sec: "" };
    var render = function () {
      sched.querySelectorAll(".date").forEach(function (b) {
        var on = b.dataset.day === state.day;
        b.classList.toggle("on", on);
        b.setAttribute("aria-selected", on ? "true" : "false");
      });
      sched.querySelectorAll(".chip").forEach(function (b) {
        var on = b.dataset.sec === state.sec;
        b.classList.toggle("on", on);
        b.setAttribute("aria-pressed", on ? "true" : "false");
      });
      sched.querySelectorAll(".day").forEach(function (d) {
        var active = d.dataset.day === state.day;
        if (active) d.removeAttribute("data-hidden"); else d.setAttribute("data-hidden", "");
        var all = d.querySelectorAll(".cls"), shown = 0;
        all.forEach(function (c) {
          var ok = !state.sec || c.dataset.sec === state.sec;
          c.hidden = !ok;
          if (ok) shown++;
        });
        d.querySelector(".empty:not(.filt)").hidden = all.length > 0;
        d.querySelector(".empty.filt").hidden = !(all.length > 0 && shown === 0);
      });
    };
    sched.addEventListener("click", function (e) {
      var b = e.target.closest(".date, .chip");
      if (!b) return;
      if (b.classList.contains("date")) state.day = b.dataset.day; else state.sec = b.dataset.sec;
      render();
    });
    render();
  }

  // ---------- форма пробного ----------
  var form = document.querySelector("[data-trial]");
  var done = document.querySelector("[data-done]");
  var select = document.getElementById("f-section");
  document.querySelectorAll("a[data-section]").forEach(function (a) {
    a.addEventListener("click", function () { if (select) select.value = a.dataset.section; });
  });
  var phone = document.getElementById("f-phone");
  if (phone) {
    // маска +7 7XX XXX XX XX: 8 в начале → +7, лишнее отрезаем
    var fmt = function (v) {
      var d = v.replace(/\D/g, "");
      // после подставленного «+7 » набрали номер целиком с 8/7 в начале — лишнюю цифру кода страны убираем
      if (d.length > 11 && /^7[78]/.test(d)) d = d.slice(1);
      if (d.charAt(0) === "8") d = "7" + d.slice(1);
      if (d && d.charAt(0) !== "7") d = "7" + d;
      d = d.slice(0, 11);
      if (!d) return "";
      var out = "+7", rest = d.slice(1);
      if (rest.length) out += " " + rest.slice(0, 3);
      if (rest.length > 3) out += " " + rest.slice(3, 6);
      if (rest.length > 6) out += " " + rest.slice(6, 8);
      if (rest.length > 8) out += " " + rest.slice(8, 10);
      return out;
    };
    phone.addEventListener("input", function () { phone.value = fmt(phone.value); });
    phone.addEventListener("focus", function () { if (!phone.value) phone.value = "+7 "; });
    phone.addEventListener("blur", function () { if (phone.value.replace(/\D/g, "").length <= 1) phone.value = ""; });
  }
  var showErr = function (code) {
    form.querySelectorAll("[data-err]").forEach(function (p) { p.hidden = p.dataset.err !== code; });
    form.querySelectorAll(".field").forEach(function (f) { f.classList.remove("bad"); });
    var field = { err_name: "f-name", err_phone: "f-phone" }[code];
    if (field) {
      var input = document.getElementById(field);
      input.parentNode.classList.add("bad");
      input.focus();
    }
  };
  if (form) {
    form.addEventListener("submit", function (e) {
      e.preventDefault();
      var name = form.elements.name.value.trim();
      var digits = form.elements.phone.value.replace(/\D/g, "");
      if (!name) return showErr("err_name");
      if (digits.length !== 11) return showErr("err_phone");
      if (!form.elements.consent.checked) return showErr("err_consent");
      showErr("");
      var btn = form.querySelector("button[type=submit]");
      btn.disabled = true;
      btn.textContent = btn.dataset.sending;
      fetch(form.action, { method: "POST", body: new FormData(form), headers: { "X-Requested-With": "fetch" } })
        .then(function (r) { return r.json().catch(function () { return { ok: false }; }); })
        .then(function (res) {
          if (res.ok) {
            form.hidden = true;
            done.hidden = false;
            // форма короче блока «Отправлено» — без прокрутки он оказался бы выше экрана
            done.setAttribute("tabindex", "-1");
            done.focus({ preventScroll: true });
            done.scrollIntoView({ block: "center" });
          } else {
            showErr(res.error && res.error.code ? res.error.code : "err_generic");
          }
        })
        .catch(function () { showErr("err_generic"); })
        .finally(function () { btn.disabled = false; btn.textContent = btn.dataset.label; });
    });
  }
  var again = document.querySelector("[data-again]");
  if (again && form) {
    again.addEventListener("click", function () {
      form.reset();
      done.hidden = true;
      form.hidden = false;
      form.elements.name.focus();
    });
  }
  // после отправки без JS адрес содержит ?trial=… — убираем, чтобы обновление страницы не показывало статус снова
  if (/[?&]trial=/.test(location.search) && history.replaceState) {
    history.replaceState(null, "", location.pathname + location.hash);
  }

  // ---------- плавающая кнопка: после героя и пока форма не на экране ----------
  var fl = document.querySelector("[data-float]");
  var hero = document.querySelector(".hero");
  var trial = document.getElementById("trial");
  if (fl && hero && trial && "IntersectionObserver" in window) {
    var heroVisible = true, trialVisible = false;
    fl.hidden = false;
    var upd = function () { fl.classList.toggle("away", heroVisible || trialVisible); };
    new IntersectionObserver(function (es) { heroVisible = es[0].isIntersecting; upd(); }, { threshold: 0.15 }).observe(hero);
    new IntersectionObserver(function (es) { trialVisible = es[0].isIntersecting; upd(); }).observe(trial);
    upd();
  }
})();
