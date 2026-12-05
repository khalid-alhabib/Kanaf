// Kanaf — the small amount of JavaScript the page needs:
// 1) show the chosen photo's name, 2) fade the toast, 3) draw the charts.

// Read colors from the CSS variables in style.css, so colors live in one place.
// Phrases and names in this device's language (English or Arabic), from the page.
// Where this browser is, so the server ends your day at your own midnight. A new timezone reloads once
// (only if the cookie was really saved, so blocked cookies can't loop).
(() => {
  const zone = Intl.DateTimeFormat().resolvedOptions().timeZone;
  const saved = (document.cookie.match(/(?:^|; )tz=([^;]*)/) || [])[1];
  if (!zone || decodeURIComponent(saved || "") === zone) return;
  document.cookie = `tz=${encodeURIComponent(zone)}; path=/; max-age=31536000; SameSite=Lax; Secure`;
  if ((document.cookie.match(/(?:^|; )tz=([^;]*)/) || [])[1]) location.reload();
})();

const I18N = JSON.parse(document.getElementById("i18n").textContent);
const T = I18N.text;
let NAMES = {};                                     // filled from /api/stats: each id's name
const playerLabel = (name) => NAMES[name] || I18N.players[name] || name;
const habitLabel = (name) => I18N.habits[name] || name;
const formatDay = (iso, options) => new Date(iso + "T12:00").toLocaleDateString(I18N.locale, options);
const logCount = (n) => (n === 1 ? T.log_count_one : T.logs_count.replace("{n}", n));

const css = getComputedStyle(document.documentElement);
const v = (name) => css.getPropertyValue(name).trim();
const COLORS = [v("--p0"), v("--p1")];
const HEAT = [
  [v("--empty"), v("--p0-h1"), v("--p0-h2"), v("--p0-h3"), v("--p0-h4")],
  [v("--empty"), v("--p1-h1"), v("--p1-h2"), v("--p1-h3"), v("--p1-h4")],
];

// ---------- 0. Back button after signing out ----------
// Some browsers restore a page from memory when you press Back. If that happens,
// reload it so the server can check you're still signed in (or send you to sign-in).
window.addEventListener("pageshow", (event) => {
  if (event.persisted) location.reload();
});

// ---------- 1. Photo picker shows the file name ----------
document.querySelectorAll(".photo input").forEach((input) => {
  input.addEventListener("change", () => {
    const label = input.nextElementSibling;
    const file = input.files[0];
    label.textContent = file ? `📷 ${file.name}` : T.add_photo;
    input.parentElement.classList.toggle("has-file", Boolean(file));
  });
});

// ---------- 1b. Shrink photos before uploading ----------
// Phone photos are 3-8 MB; the server accepts up to 4 MB. Resizing to 1280px
// as a JPEG makes them ~200 KB, which also keeps the database small.
const MAX_SIDE = 1280;

async function shrink(file) {
  const bitmap = await createImageBitmap(file);
  const scale = Math.min(1, MAX_SIDE / Math.max(bitmap.width, bitmap.height));
  const canvas = document.createElement("canvas");
  canvas.width = Math.round(bitmap.width * scale);
  canvas.height = Math.round(bitmap.height * scale);
  canvas.getContext("2d").drawImage(bitmap, 0, 0, canvas.width, canvas.height);
  const blob = await new Promise((done) => canvas.toBlob(done, "image/jpeg", 0.8));
  return new File([blob], "proof.jpg", { type: "image/jpeg" });
}

document.querySelectorAll(".log-form").forEach((form) => {
  form.addEventListener("submit", async (event) => {
    const input = form.querySelector('input[type="file"]');
    const button = form.querySelector(".big-button");
    if (!input.files[0]) return; // no photo: submit normally
    event.preventDefault();
    button.disabled = true;
    button.textContent = T.uploading;
    try {
      const small = await shrink(input.files[0]);
      const list = new DataTransfer();
      list.items.add(small);
      input.files = list.files;
    } catch (error) {
      console.warn("Couldn't shrink photo, sending original:", error);
    }
    form.submit();
  });
});

// ---------- 1b2. Private habit: note optional, no photo ----------
document.querySelectorAll(".log-form").forEach((form) => {
  const note = form.querySelector('textarea[name="note"]');
  const photo = form.querySelector(".photo");
  const hint = form.querySelector(".private-hint");
  // Notes and photos are written in the iPhone app (sealed end to end), so the form may have neither.
  const placeholder = note?.placeholder;
  const update = () => {
    const isPrivate = Boolean(form.querySelector('input[name="habit"]:checked')?.hasAttribute("data-private"));
    if (note) { note.required = !isPrivate; note.placeholder = isPrivate ? T.private_placeholder : placeholder; }
    if (photo) { photo.hidden = isPrivate; if (isPrivate) photo.querySelector("input").value = ""; }
    hint.hidden = !isPrivate;
  };
  form.querySelectorAll('input[name="habit"]').forEach((radio) => radio.addEventListener("change", update));
  update();
});

// ---------- 1c. Ask before deleting a log ----------
document.querySelectorAll(".delete-form").forEach((form) => {
  form.addEventListener("submit", (event) => {
    if (!confirm(T.delete_confirm)) event.preventDefault();
  });
});

// ---------- 2. Toast fades out after a few seconds ----------
document.querySelectorAll(".toast").forEach((toast) => {
  setTimeout(() => toast.classList.add("hide"), 3500);
  setTimeout(() => toast.remove(), 4000);
});

// ---------- 3. Charts ----------
Chart.defaults.font.family = v("--body");
Chart.defaults.color = v("--muted");
Chart.defaults.plugins.tooltip.backgroundColor = v("--inverse");
Chart.defaults.plugins.tooltip.padding = 10;
Chart.defaults.plugins.tooltip.cornerRadius = 8;
Chart.defaults.plugins.tooltip.boxPadding = 4;
Chart.defaults.plugins.legend.labels.usePointStyle = true;
Chart.defaults.plugins.legend.labels.pointStyle = "rectRounded";

fetch("/api/stats")
  .then((response) => response.json())
  .then((data) => {
    NAMES = data.names || {};
    drawRace(data);
    drawHabits(data);
    drawHeatmaps(data);
  })
  .catch((error) => console.error("Couldn't load stats:", error));

// Writes each player's name at the end of their line, so you don't need the legend to read it.
const endLabels = {
  id: "endLabels",
  afterDatasetsDraw(chart) {
    const { ctx } = chart;
    chart.data.datasets.forEach((dataset, i) => {
      const meta = chart.getDatasetMeta(i);
      const last = meta.data[meta.data.length - 1];
      if (!last || meta.hidden) return;
      ctx.save();
      ctx.font = `600 13px ${v("--body")}`;
      ctx.fillStyle = v("--ink");
      ctx.textBaseline = "middle";
      ctx.textAlign = "left";   // always grow rightwards from the line's end, also in Arabic
      // Nudge labels apart if both lines end at the same height
      const nudge = i === 0 ? -8 : 8;
      ctx.fillText(`${dataset.label} ${dataset.data.at(-1)}`, last.x + 8, last.y + nudge);
      ctx.restore();
    });
  },
};

function drawRace(data) {
  new Chart(document.getElementById("raceChart"), {
    type: "line",
    data: {
      labels: data.labels.map((iso) => formatDay(iso, { month: "short", day: "numeric" })),
      datasets: data.players.map((name, i) => ({
        label: playerLabel(name),
        data: data.race[name],
        borderColor: COLORS[i],
        backgroundColor: COLORS[i],
        borderWidth: 2,
        pointRadius: 0,
        pointHoverRadius: 5,
        pointHoverBorderColor: "#fff",
        pointHoverBorderWidth: 2,
        tension: 0.25,
      })),
    },
    options: {
      maintainAspectRatio: false,
      layout: { padding: { right: innerWidth < 600 ? 72 : 90 } },
      interaction: { mode: "index", intersect: false }, // hover anywhere to see both players
      plugins: { legend: { display: false } },   // names are written at the end of each line
      scales: {
        x: { grid: { display: false }, border: { display: false }, ticks: { maxTicksLimit: innerWidth < 600 ? 4 : 8, maxRotation: 0 } },
        y: { beginAtZero: true, ticks: { precision: 0 }, grid: { color: v("--rule") }, border: { display: false } },
      },
    },
    plugins: [endLabels],
  });
}

// Writes the number at the end of each bar (skips zeros).
const barValues = {
  id: "barValues",
  afterDatasetsDraw(chart) {
    const { ctx } = chart;
    ctx.save();
    ctx.font = `600 12px ${v("--body")}`;
    ctx.fillStyle = v("--ink");
    ctx.textBaseline = "middle";
    ctx.textAlign = "left";
    chart.data.datasets.forEach((dataset, i) => {
      chart.getDatasetMeta(i).data.forEach((bar, j) => {
        if (dataset.data[j]) ctx.fillText(dataset.data[j], bar.x + 6, bar.y);
      });
    });
    ctx.restore();
  },
};

function drawHabits(data) {
  new Chart(document.getElementById("habitChart"), {
    type: "bar",
    data: {
      labels: data.habits.names.map(habitLabel),
      datasets: data.players.map((name, i) => ({
        label: playerLabel(name),
        data: data.habits.counts[name],
        backgroundColor: COLORS[i],
        borderRadius: 4,
        borderSkipped: "start", // round only the end of each bar
        barPercentage: 0.9,
        categoryPercentage: 0.7,
      })),
    },
    plugins: [barValues],
    options: {
      indexAxis: "y", // horizontal bars
      maintainAspectRatio: false,
      layout: { padding: { right: 28 } },   // room for the number after the longest bar
      plugins: { legend: { position: "top", align: "start", labels: { boxWidth: 8, boxHeight: 8, padding: 16 } } },
      scales: {
        x: { beginAtZero: true, ticks: { precision: 0 }, grid: { color: v("--rule") }, border: { display: false } },
        y: { grid: { display: false }, border: { display: false } },
      },
    },
  });
}

function drawHeatmaps(data) {
  const box = document.getElementById("heatmaps");
  const tooltip = document.getElementById("tooltip");

  data.players.forEach((name, i) => {
    const wrap = document.createElement("div");
    wrap.innerHTML = `<p class="heatmap-name"></p><div class="heat-grid"></div>`;
    wrap.querySelector(".heatmap-name").textContent = playerLabel(name);
    const grid = wrap.querySelector(".heat-grid");

    data.heatmap[name].forEach(({ date, count }) => {
      const cell = document.createElement("div");
      cell.className = "heat-cell";
      cell.style.background = HEAT[i][Math.min(count, 4)];
      const day = formatDay(date, { weekday: "short", month: "short", day: "numeric" });
      const text = `${day}: ${logCount(count)}`;
      cell.setAttribute("aria-label", text);
      cell.addEventListener("mouseenter", () => { tooltip.textContent = text; tooltip.hidden = false; });
      cell.addEventListener("mousemove", (e) => {
        tooltip.style.left = `${e.clientX + 12}px`;
        tooltip.style.top = `${e.clientY - 36}px`;
      });
      cell.addEventListener("mouseleave", () => { tooltip.hidden = true; });
      grid.appendChild(cell);
    });

    box.appendChild(wrap);
  });

  // Legend: less → more
  const key = document.createElement("div");
  key.className = "heat-key";
  // Built element by element (no inline HTML styles), so the strict security policy allows it.
  key.append(`${T.less} `);
  HEAT[0].forEach((color) => {
    const swatch = document.createElement("i");
    swatch.style.background = color;
    key.append(swatch);
  });
  key.append(` ${T.more}`);
  box.appendChild(key);
}
