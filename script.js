/* =====================================================
   ANGRAU FARM STATION – script.js
   Node data, Chart.js, live simulation
   ===================================================== */

// ── NODE CONFIG ──────────────────────────────────────
const NODES = {
  'LAM-CHL-F1': {
    gps:  'Lat 16.12345678°S Lon 80.32456789°E',
    crop: 'Cotton', dos: '24.11.21', cropHt: 201.8,
    macro: { temp:37.72, hum:46.40, pres:1.0000, lux:4.36,  wind:0.03, dir:'W',  rain:0.00 },
    micro: { temp:36.04, hum:44.98, pres:1.0000, lux:4.22,  wind:0.07 },
    soil:  { n:142, p:38, k:210, ph:6.8, tds:480, moist:34.2 }
  },
  'GNT-APR-F2': {
    gps:  'Lat 16.30678°N Lon 80.43512°E',
    crop: 'Rice', dos: '15.06.24', cropHt: 88.4,
    macro: { temp:33.12, hum:68.22, pres:1.0011, lux:12.50, wind:3.20, dir:'NE', rain:4.20 },
    micro: { temp:31.88, hum:72.14, pres:1.0015, lux:9.80,  wind:1.50 },
    soil:  { n:178, p:52, k:195, ph:6.2, tds:620, moist:58.4 }
  },
  'VJA-PDY-F3': {
    gps:  'Lat 16.50234°N Lon 80.64821°E',
    crop: 'Paddy', dos: '01.07.24', cropHt: 42.3,
    macro: { temp:34.50, hum:72.10, pres:0.9988, lux:8.30,  wind:5.10, dir:'SE', rain:12.50 },
    micro: { temp:33.20, hum:78.44, pres:0.9992, lux:6.20,  wind:2.30 },
    soil:  { n:165, p:44, k:230, ph:6.5, tds:380, moist:72.8 }
  },
  'NLR-CHI-F4': {
    gps:  'Lat 14.44120°N Lon 79.98834°E',
    crop: 'Chilli', dos: '10.09.23', cropHt: 115.6,
    macro: { temp:39.20, hum:38.50, pres:0.9942, lux:22.40, wind:8.60, dir:'SW', rain:0.00 },
    micro: { temp:37.80, hum:41.22, pres:0.9950, lux:18.90, wind:4.20 },
    soil:  { n:118, p:29, k:188, ph:7.2, tds:540, moist:21.6 }
  }
};

let curNode = 'LAM-CHL-F1';
let curView = 'day';
const CH = {};   // chart instances

// ── DATA GENERATION ──────────────────────────────────
function genData(type, n) {
  const cfg = {
    temp:  { b:33,    a:7,     pk:13, ns:0.8  },
    hum:   { b:63,    a:-22,   pk:13, ns:2    },
    pres:  { b:1.0002,a:-0.004,pk:13, ns:0.0004 },
    wind:  { b:2,     a:5,     pk:14, ns:1.2  },
    rain:  { sparse:true },
    n:     { b:140,   a:0,     pk:12, ns:4    },
    p:     { b:38,    a:0,     pk:12, ns:1.5  },
    k:     { b:210,   a:0,     pk:12, ns:6    },
    ph:    { b:6.8,   a:0,     pk:12, ns:0.04 },
    tds:   { b:480,   a:0,     pk:12, ns:12   },
    moist: { b:34,    a:-4,    pk:14, ns:1.2  },
    cropht:{ grow:true, b:198 },
    lux:   { solar:true }
  };
  const c = cfg[type] || cfg.temp;
  const arr = [];
  for (let i = 0; i < n; i++) {
    let v;
    if (c.sparse) {
      v = Math.random() < 0.06 ? +(Math.random() * 5).toFixed(2) : 0;
    } else if (c.solar) {
      const hr = n === 24 ? i : Math.floor(i / n * 24);
      v = (hr >= 6 && hr <= 18) ? +(85000 * Math.sin((hr - 6) * Math.PI / 12) + (Math.random() - 0.5) * 4000).toFixed(1) : 0;
      v = Math.max(0, v);
    } else if (c.grow) {
      v = +(c.b + i * 0.04 + (Math.random() - 0.5) * 0.4).toFixed(2);
    } else {
      const cyc = Math.sin((i - c.pk) * Math.PI / (n / 2));
      v = +(c.b + c.a * cyc + (Math.random() - 0.5) * 2 * c.ns).toFixed(
        type === 'pres' || type === 'ph' ? 4 : 2
      );
    }
    arr.push(Math.max(0, v));
  }
  return arr;
}

function getLabels(view) {
  if (view === 'day')   return Array.from({length:24}, (_,i) => String(i).padStart(2,'0'));
  if (view === 'week')  return ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
  return Array.from({length:30}, (_,i) => String(i + 1));
}

function nPts(view) { return view === 'day' ? 24 : view === 'week' ? 7 : 30; }

// ── CHART COLOURS (match screenshot) ─────────────────
const CCOLOR = {
  temp:  '#e53935',   // red
  hum:   '#039be5',   // blue
  pres:  '#8e24aa',   // purple
  wind:  '#00897b',   // teal-green
  lux:   '#f9a825',   // amber/orange
  rain:  '#1e88e5',   // blue
  n:     '#f57f17',   // orange
  p:     '#6d4c41',   // brown
  k:     '#7b1fa2',   // purple
  ph:    '#c62828',   // red
  tds:   '#0277bd',   // blue
  moist: '#2e7d32',   // green
  cropht:'#558b2f'    // olive
};

function makeChart(id, type, color) {
  const canvas = document.getElementById(id);
  if (!canvas) return;
  if (CH[id]) { CH[id].destroy(); delete CH[id]; }

  const n      = nPts(curView);
  const labels = getLabels(curView);
  const data   = genData(type, n);
  const dmax   = data.map(v => +(v * 1.04 + 0.01).toFixed(4));
  const dmin   = data.map(v => Math.max(0, +(v * 0.96 - 0.01).toFixed(4)));

  CH[id] = new Chart(canvas.getContext('2d'), {
    type: 'line',
    data: {
      labels,
      datasets: [
        { label: type.charAt(0).toUpperCase() + type.slice(1),
          data, borderColor: color, backgroundColor: color + '30',
          fill: true, tension: 0.4,
          pointRadius: n > 15 ? 3 : 4, pointHoverRadius: 5,
          borderWidth: 2 },
        { label: 'max', data: dmax,
          borderColor: color + 'aa', fill: false, tension: 0.4,
          pointRadius: 0, borderWidth: 1, borderDash: [4,3] },
        { label: 'min', data: dmin,
          borderColor: color + '66', fill: false, tension: 0.4,
          pointRadius: 0, borderWidth: 1, borderDash: [2,4] }
      ]
    },
    options: {
      responsive: true,
      maintainAspectRatio: false,
      animation: { duration: 350 },
      plugins: {
        legend: {
          display: true,
          labels: { color:'#444', font:{size:9,family:'Arial'}, boxWidth:10, padding:4 }
        },
        tooltip: {
          backgroundColor:'#fff', borderColor:'#bbb', borderWidth:1,
          titleColor:'#222', bodyColor:'#444', padding:5, displayColors:true
        }
      },
      scales: {
        x: { ticks:{color:'#666',font:{size:8,family:'Arial'},maxRotation:0,autoSkip:true,maxTicksLimit:8}, grid:{color:'#eeeeee'} },
        y: { ticks:{color:'#666',font:{size:8,family:'Arial'}}, grid:{color:'#eeeeee'} }
      }
    }
  });
}

function buildAllCharts() {
  makeChart('cMacroTemp', 'temp',   CCOLOR.temp);
  makeChart('cMacroHum',  'hum',    CCOLOR.hum);
  makeChart('cMacroPres', 'pres',   CCOLOR.pres);
  makeChart('cMacroWind', 'wind',   CCOLOR.wind);
  makeChart('cMacroLux',  'lux',    CCOLOR.lux);
  makeChart('cMacroRain', 'rain',   CCOLOR.rain);

  makeChart('cMicroTemp', 'temp',   CCOLOR.temp);
  makeChart('cMicroHum',  'hum',    CCOLOR.hum);
  makeChart('cMicroPres', 'pres',   CCOLOR.pres);
  makeChart('cMicroWind', 'wind',   CCOLOR.wind);
  makeChart('cMicroLux',  'lux',    CCOLOR.lux);
  makeChart('cCropHt',    'cropht', CCOLOR.cropht);

  makeChart('cSoilN',   'n',     CCOLOR.n);
  makeChart('cSoilP',   'p',     CCOLOR.p);
  makeChart('cSoilPH',  'ph',    CCOLOR.ph);
  makeChart('cTDS',     'tds',   CCOLOR.tds);
  makeChart('cMoisture','moist', CCOLOR.moist);
  makeChart('cSoilK',   'k',     CCOLOR.k);
}

// ── SENSOR CARDS ─────────────────────────────────────
function jit(v, r) { return +(v + (Math.random() - 0.5) * r).toFixed(2); }

function updateCards(nid) {
  const nd = NODES[nid];
  if (!nd) return;

  document.getElementById('gpsCoords').textContent = nd.gps;

  // Macro
  document.getElementById('m-temp').textContent     = jit(nd.macro.temp, 0.3) + ' °C';
  document.getElementById('m-temp-max').textContent = +(nd.macro.temp + 1.84).toFixed(2);
  document.getElementById('m-temp-min').textContent = +(nd.macro.temp - 3.96).toFixed(2);
  document.getElementById('m-hum').textContent      = jit(nd.macro.hum, 0.5) + ' %';
  document.getElementById('m-hum-max').textContent  = +(nd.macro.hum + 4.99).toFixed(2);
  document.getElementById('m-hum-min').textContent  = +(nd.macro.hum - 6.01).toFixed(2);
  document.getElementById('m-pres').textContent     = jit(nd.macro.pres, 0.0002).toFixed(4) + ' bar';
  document.getElementById('m-pres-max').textContent = +(nd.macro.pres + 0.0012).toFixed(4);
  document.getElementById('m-pres-min').textContent = +(nd.macro.pres - 0.0042).toFixed(4);
  document.getElementById('m-lux').textContent      = jit(nd.macro.lux, 0.4) + ' lx';
  document.getElementById('m-lux-max').textContent  = +(nd.macro.lux * 36).toFixed(1);
  document.getElementById('m-lux-min').textContent  = '0';
  document.getElementById('m-wind').textContent     = jit(nd.macro.wind, 0.2) + ' km/h';
  document.getElementById('m-wind-max').textContent = +(nd.macro.wind + 1).toFixed(0);
  document.getElementById('m-wind-min').textContent = '0';
  document.getElementById('m-dir').textContent      = nd.macro.dir;
  document.getElementById('m-rain').textContent     = nd.macro.rain.toFixed(2) + ' mm';

  // Micro
  document.getElementById('u-temp').textContent     = jit(nd.micro.temp, 0.3) + ' °C';
  document.getElementById('u-temp-max').textContent = +(nd.micro.temp + 1.39).toFixed(2);
  document.getElementById('u-temp-min').textContent = +(nd.micro.temp - 2.71).toFixed(2);
  document.getElementById('u-hum').textContent      = jit(nd.micro.hum, 0.5) + ' %';
  document.getElementById('u-hum-max').textContent  = +(nd.micro.hum + 8.08).toFixed(2);
  document.getElementById('u-hum-min').textContent  = +(nd.micro.hum - 3.92).toFixed(2);
  document.getElementById('u-pres').textContent     = jit(nd.micro.pres, 0.0002).toFixed(4) + ' bar';
  document.getElementById('u-pres-max').textContent = +(nd.micro.pres + 0.0024).toFixed(4);
  document.getElementById('u-pres-min').textContent = +(nd.micro.pres - 0.0028).toFixed(4);
  document.getElementById('u-lux').textContent      = jit(nd.micro.lux, 0.3) + ' lx';
  document.getElementById('u-lux-max').textContent  = +(nd.micro.lux + 0.45).toFixed(2);
  document.getElementById('u-lux-min').textContent  = +(nd.micro.lux - 0.55).toFixed(2);
  document.getElementById('u-wind').textContent     = jit(nd.micro.wind, 0.1) + ' km/h';
  document.getElementById('u-wind-max').textContent = +(nd.micro.wind + 1).toFixed(0);
  document.getElementById('u-wind-min').textContent = '0';

  // Crop
  document.getElementById('cropType').textContent   = nd.crop;
  document.getElementById('cropDOS').textContent    = nd.dos;
  document.getElementById('cropHeight').textContent = jit(nd.cropHt, 0.3) + ' cm';

  // Soil
  document.getElementById('soil-n').textContent     = Math.round(jit(nd.soil.n, 3))    + ' mg/kg';
  document.getElementById('soil-p').textContent     = Math.round(jit(nd.soil.p, 1.5))  + ' mg/kg';
  document.getElementById('soil-k').textContent     = Math.round(jit(nd.soil.k, 5))    + ' mg/kg';
  document.getElementById('soil-ph').textContent    = jit(nd.soil.ph, 0.03).toFixed(1);
  document.getElementById('soil-tds').textContent   = Math.round(jit(nd.soil.tds, 8))  + ' ppm';
  document.getElementById('soil-moist').textContent = jit(nd.soil.moist, 0.5).toFixed(1) + ' %';

  // Compass rotation
  const dirs = {N:0,NE:45,E:90,SE:135,S:180,SW:225,W:270,NW:315};
  const ang = dirs[nd.macro.dir] !== undefined ? dirs[nd.macro.dir] : 270;
  const ico = document.getElementById('compassIco');
  if (ico) ico.style.transform = `rotate(${ang}deg)`;
}

function updateTimestamp() {
  const el = document.getElementById('lastUpdate');
  if (!el) return;
  const now = new Date();
  el.textContent = 'Last Update: ' + now.toLocaleString('en-IN', {
    day:'2-digit', month:'2-digit', year:'numeric',
    hour:'2-digit', minute:'2-digit', second:'2-digit', hour12:false
  });
}

// ── TAB SWITCH ───────────────────────────────────────
function switchTab(tab) {
  ['macro','micro','soil'].forEach(t => {
    const panel = document.getElementById('tab' + t.charAt(0).toUpperCase() + t.slice(1));
    const btn   = document.getElementById('tabBtn' + t.charAt(0).toUpperCase() + t.slice(1));
    if (panel) panel.classList.remove('tab-active-panel');
    if (btn)   btn.classList.remove('tab-active');
  });
  const activePanel = document.getElementById('tab' + tab.charAt(0).toUpperCase() + tab.slice(1));
  const activeBtn   = document.getElementById('tabBtn' + tab.charAt(0).toUpperCase() + tab.slice(1));
  if (activePanel) activePanel.classList.add('tab-active-panel');
  if (activeBtn)   activeBtn.classList.add('tab-active');
}

// ── NODE SWITCH ──────────────────────────────────────
function switchNode(nid) {
  curNode = nid;
  updateCards(nid);
  buildAllCharts();
}

// ── VIEW SWITCH ──────────────────────────────────────
function switchView(view) {
  curView = view;
  buildAllCharts();
}

// ── DATE CHANGE ──────────────────────────────────────
function onDateChange() {
  buildAllCharts();
  updateTimestamp();
}

// ── SOIL TOGGLE ──────────────────────────────────────
function toggleSoil() {
  const p = document.getElementById('soilPanel');
  const a = document.getElementById('soilArrow');
  if (!p) return;
  const open = p.style.display !== 'none';
  p.style.display = open ? 'none' : 'block';
  if (a) a.textContent = open ? '▶' : '▼';
}

// ── DOWNLOAD CSV ─────────────────────────────────────
function downloadData() {
  const nd   = NODES[curNode];
  const date = document.getElementById('dateInput').value;
  const rows = [
    ['Parameter','Macro','Micro','Unit'],
    ['Date',date,'',''],['Node',curNode,'',''],
    ['Temperature',nd.macro.temp,nd.micro.temp,'°C'],
    ['Humidity',nd.macro.hum,nd.micro.hum,'%'],
    ['Pressure',nd.macro.pres,nd.micro.pres,'bar'],
    ['Light',nd.macro.lux,nd.micro.lux,'lx'],
    ['Wind',nd.macro.wind,nd.micro.wind,'km/h'],
    ['Direction',nd.macro.dir,'',''],
    ['Rainfall',nd.macro.rain,'','mm'],
    ['Crop',nd.crop,'',''],['Height',nd.cropHt,'','cm'],
    ['N',nd.soil.n,'','mg/kg'],['P',nd.soil.p,'','mg/kg'],
    ['K',nd.soil.k,'','mg/kg'],['pH',nd.soil.ph,'',''],
    ['TDS',nd.soil.tds,'','ppm'],['Moisture',nd.soil.moist,'','%']
  ];
  const csv  = rows.map(r => r.join(',')).join('\n');
  const blob = new Blob([csv], {type:'text/csv'});
  const url  = URL.createObjectURL(blob);
  const a    = document.createElement('a');
  a.href     = url;
  a.download = `ANGRAU_${curNode}_${date}.csv`;
  a.click();
  URL.revokeObjectURL(url);
}

// ── SEND SMS ─────────────────────────────────────────
function sendSMS() {
  const num = document.getElementById('mobileNum').value.trim();
  if (!num) { alert('Please enter a mobile number.'); return; }
  alert('Advisory SMS queued for: ' + num);
}

// ── LIVE SIMULATION ──────────────────────────────────
setInterval(() => updateCards(curNode), 8000);
setInterval(updateTimestamp, 30000);

// Push new hourly data point to macro charts every 60s
let liveHr = 18;
setInterval(() => {
  if (curView !== 'day') return;
  liveHr = (liveHr + 1) % 24;
  const lbl = String(liveHr).padStart(2, '0');
  const liveMap = {
    cMacroTemp:'temp', cMacroHum:'hum', cMacroPres:'pres',
    cMacroWind:'wind', cMacroLux:'lux', cMacroRain:'rain'
  };
  Object.entries(liveMap).forEach(([id, type]) => {
    const c = CH[id];
    if (!c) return;
    const newVal = genData(type, 1)[0];
    c.data.labels.push(lbl);
    c.data.datasets[0].data.push(newVal);
    if (c.data.labels.length > 24) {
      c.data.labels.shift();
      c.data.datasets.forEach(ds => ds.data.shift());
    }
    c.update('none');
  });
}, 60000);

// ── INIT ─────────────────────────────────────────────
window.addEventListener('load', () => {
  updateCards(curNode);
  updateTimestamp();
  buildAllCharts();
});
