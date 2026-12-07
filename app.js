(function () {
  const {
    SPLIT_META,
    INITIAL_SESSIONS,
    getNextSplit,
    buildPlanForSplit,
    parseCompactSets,
    calcSessionVolume,
    formatLogMarkdown,
    roundWeight
  } = window.TrackerData;

  const STORAGE_SESSIONS = 't11_sessions_en_v1';
  const STORAGE_DRAFT = 't11_draft_en_v1';

  const state = {
    sessions: loadSessions(),
    activeScreen: 'today',
    selectedSplit: null,
    selectedExerciseKey: null,
    selectedNoteTag: '',
    draftEntries: loadDraft(),
    chartMetric: 'volume',
    currentPoints: [],
    restTimer: { running: false, remaining: 90, intervalId: null }
  };

  state.selectedSplit = getNextSplit(state.sessions);

  function loadSessions() {
    try {
      const raw = localStorage.getItem(STORAGE_SESSIONS);
      if (raw) {
        const parsed = JSON.parse(raw);
        if (Array.isArray(parsed) && parsed.length) return parsed;
      }
    } catch {}
    return INITIAL_SESSIONS;
  }

  function saveSessions() {
    localStorage.setItem(STORAGE_SESSIONS, JSON.stringify(state.sessions));
  }

  function loadDraft() {
    try {
      const raw = localStorage.getItem(STORAGE_DRAFT);
      if (raw) return JSON.parse(raw);
    } catch {}
    return [];
  }

  function saveDraft() {
    localStorage.setItem(STORAGE_DRAFT, JSON.stringify(state.draftEntries));
  }

  function showToast(msg) {
    const el = document.getElementById('toast');
    el.textContent = msg;
    el.classList.add('show');
    clearTimeout(showToast._t);
    showToast._t = setTimeout(() => el.classList.remove('show'), 2200);
  }

  function animateNumeric(el, fromVal, toVal, decimals, suffix) {
    if (window.matchMedia('(prefers-reduced-motion: reduce)').matches || fromVal === toVal) {
      el.textContent = `${toVal.toFixed(decimals)}${suffix || ''}`;
      return;
    }
    const start = performance.now();
    const duration = 220;
    function step(now) {
      const t = Math.min(1, (now - start) / duration);
      const eased = 1 - Math.pow(1 - t, 3);
      const val = fromVal + (toVal - fromVal) * eased;
      el.textContent = `${val.toFixed(decimals)}${suffix || ''}`;
      if (t < 1) requestAnimationFrame(step);
    }
    requestAnimationFrame(step);
  }

  function animateInputValue(input, targetVal, decimals) {
    const fromVal = parseFloat(input.value);
    if (Number.isNaN(fromVal) || fromVal === targetVal || window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
      input.value = targetVal;
      return;
    }
    input.classList.add('tick');
    setTimeout(() => input.classList.remove('tick'), 160);
    const start = performance.now();
    const duration = 200;
    function step(now) {
      const t = Math.min(1, (now - start) / duration);
      const eased = 1 - Math.pow(1 - t, 3);
      const val = fromVal + (targetVal - fromVal) * eased;
      input.value = decimals > 0 ? (Math.round(val * 10) / 10) : Math.round(val);
      if (t < 1) {
        requestAnimationFrame(step);
      } else {
        input.value = targetVal;
      }
    }
    requestAnimationFrame(step);
  }

  function todayISO() {
    const d = new Date();
    const y = d.getFullYear();
    const m = String(d.getMonth() + 1).padStart(2, '0');
    const day = String(d.getDate()).padStart(2, '0');
    return `${y}-${m}-${day}`;
  }

  function formatEnDate(iso) {
    const [y, m, d] = iso.split('-').map(Number);
    const dt = new Date(y, m - 1, d);
    return dt.toLocaleDateString('en-US', { day: 'numeric', month: 'long' });
  }

  function daysBetween(isoA, isoB) {
    const a = new Date(isoA + 'T00:00:00');
    const b = new Date(isoB + 'T00:00:00');
    return Math.max(0, Math.round((b - a) / 86400000));
  }

  // Navigation
  function switchScreen(name) {
    state.activeScreen = name;
    document.querySelectorAll('.screen').forEach((s) => s.classList.toggle('active', s.id === `screen-${name}`));
    document.querySelectorAll('.tab-btn').forEach((b) => b.classList.toggle('active', b.dataset.screen === name));

    const titles = { today: 'Today', log: 'Log', progress: 'Progress' };
    document.getElementById('screen-title').textContent = titles[name];

    if (name === 'today') renderToday();
    if (name === 'log') renderLogScreen();
    if (name === 'progress') renderProgress();
  }

  // SCREEN 1: TODAY
  function renderToday() {
    const today = todayISO();
    document.getElementById('today-date-label').textContent = formatEnDate(today);

    const plan = buildPlanForSplit(state.sessions, state.selectedSplit);
    document.getElementById('cycle-badge-text').textContent = plan.meta.short;
    document.getElementById('hero-split-title').textContent = plan.meta.short;
    document.getElementById('hero-rule-text').textContent = plan.meta.ruleNote;

    const sorted = [...state.sessions].sort((a, b) => b.date.localeCompare(a.date));
    const lastOverall = sorted[0];
    const daysGap = lastOverall ? daysBetween(lastOverall.date, today) : 0;
    const daysPill = document.getElementById('hero-days-pill');
    daysPill.textContent = daysGap === 0 ? 'Trained today' : `${daysGap}d rest`;
    daysPill.className = `micro-delta ${daysGap >= 2 ? 'positive' : 'warn'}`;

    document.getElementById('prev-split-date').textContent = plan.prevSession
      ? `prev ${plan.prevSession.date.slice(5).replace('-', '.')}`
      : 'first session';

    document.querySelectorAll('.split-chip').forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.split === state.selectedSplit);
    });

    const list = document.getElementById('today-plan-list');
    list.innerHTML = '';

    for (const item of plan.items) {
      const unit = item.unit || 'kg';
      const card = document.createElement('button');
      card.type = 'button';
      card.className = 'exercise-card';
      card.innerHTML = `
        <div>
          <div class="exercise-name">${item.name}</div>
          <div class="exercise-prev">${item.prevSummary}${item.prevNote ? ` · ${item.prevNote}` : ''}</div>
        </div>
        <div class="exercise-target">
          <div class="target-weight tabular-nums">${item.targetWeight} ${unit}</div>
          <div class="target-sets">${item.targetSets}×${item.targetReps} · ${item.rationale}</div>
        </div>
      `;
      card.addEventListener('click', () => {
        state.selectedExerciseKey = item.key;
        switchScreen('log');
      });
      list.appendChild(card);
    }
  }

  // SCREEN 2: QUICK LOG
  function renderLogScreen() {
    const plan = buildPlanForSplit(state.sessions, state.selectedSplit);
    const select = document.getElementById('log-exercise-select');
    select.innerHTML = '';

    for (const item of plan.items) {
      const opt = document.createElement('option');
      opt.value = item.key;
      opt.textContent = item.name;
      select.appendChild(opt);
    }

    if (!state.selectedExerciseKey || !plan.items.some((i) => i.key === state.selectedExerciseKey)) {
      state.selectedExerciseKey = plan.items[0]?.key || null;
    }
    select.value = state.selectedExerciseKey;
    syncInputsToSelectedExercise(plan);
    renderDraftSets();
  }

  function syncInputsToSelectedExercise(plan) {
    const item = plan.items.find((i) => i.key === state.selectedExerciseKey) || plan.items[0];
    if (!item) return;
    const unit = item.unit || 'kg';
    document.getElementById('weight-unit-label').textContent = unit;
    const wInput = document.getElementById('input-weight');
    const rInput = document.getElementById('input-reps');
    wInput.step = item.step >= 5 ? 5 : 0.5;
    animateInputValue(wInput, item.targetWeight, 1);
    animateInputValue(rInput, item.targetReps, 0);
    document.getElementById('log-target-hint').textContent =
      `Target: ${item.targetWeight} ${unit} × ${item.targetReps} (${item.targetSets} sets) · ${item.rationale}`;
    syncRepChips(item.targetReps);
  }

  function syncRepChips(reps) {
    document.querySelectorAll('.rep-chip').forEach((btn) => {
      btn.classList.toggle('active', Number(btn.dataset.rep) === Number(reps));
    });
  }

  function addSetToDraft(key, name, w, r, note) {
    let entry = state.draftEntries.find((e) => e.key === key);
    if (!entry) {
      entry = { key, name, sets: [], note: '' };
      state.draftEntries.push(entry);
    }
    entry.sets.push({ w, r });
    if (note && note !== 'clean') {
      entry.note = note;
    }
    saveDraft();
    renderDraftSets();
  }

  function renderDraftSets() {
    const list = document.getElementById('draft-sets-list');
    list.innerHTML = '';

    if (!state.draftEntries.length) {
      list.innerHTML = '<div class="mono-muted" style="padding: 8px 4px;">No sets logged yet.</div>';
      return;
    }

    state.draftEntries.forEach((entry, idx) => {
      const row = document.createElement('div');
      row.className = 'draft-item';
      const setsText = entry.sets.map((s) => `${s.w}×${s.r}`).join(', ');
      row.innerHTML = `
        <div>
          <div class="draft-item-name">${entry.name}</div>
          <div class="draft-item-sets">${setsText}${entry.note ? ` (${entry.note})` : ''}</div>
        </div>
        <button type="button" class="draft-del" aria-label="Remove">×</button>
      `;
      row.querySelector('.draft-del').addEventListener('click', () => {
        state.draftEntries.splice(idx, 1);
        saveDraft();
        renderDraftSets();
      });
      list.appendChild(row);
    });
  }

  // Rest Timer
  function toggleRestTimer() {
    const pill = document.getElementById('rest-timer-pill');
    const display = document.getElementById('rest-timer-display');

    if (state.restTimer.running) {
      clearInterval(state.restTimer.intervalId);
      state.restTimer.running = false;
      state.restTimer.remaining = 90;
      pill.classList.remove('running');
      display.textContent = '90s';
      return;
    }

    state.restTimer.running = true;
    state.restTimer.remaining = 90;
    pill.classList.add('running');
    display.textContent = '90s';

    state.restTimer.intervalId = setInterval(() => {
      state.restTimer.remaining -= 1;
      if (state.restTimer.remaining <= 0) {
        clearInterval(state.restTimer.intervalId);
        state.restTimer.running = false;
        pill.classList.remove('running');
        display.textContent = 'Ready';
        showToast('90s rest complete');
      } else {
        display.textContent = `${state.restTimer.remaining}s`;
      }
    }, 1000);
  }

  // SCREEN 3: PROGRESS & HAIRLINE SVG CURVE
  function renderProgress() {
    const sorted = [...state.sessions].sort((a, b) => a.date.localeCompare(b.date));
    const today = todayISO();
    const weekCount = sorted.filter((s) => daysBetween(s.date, today) <= 7).length;
    const weekEl = document.getElementById('kpi-sessions-week');
    animateNumeric(weekEl, parseFloat(weekEl.textContent) || 0, weekCount, 0, '');

    const lastVol = sorted.length ? Math.round(calcSessionVolume(sorted[sorted.length - 1])) : 0;
    const prevVol = sorted.length > 1 ? Math.round(calcSessionVolume(sorted[sorted.length - 2])) : lastVol;
    const pct = prevVol > 0 ? Math.round(((lastVol - prevVol) / prevVol) * 100) : 0;

    const volEl = document.getElementById('kpi-volume');
    animateNumeric(volEl, parseFloat(volEl.textContent) || 0, lastVol / 1000, 1, ' t');
    const deltaEl = document.getElementById('kpi-volume-delta');
    deltaEl.textContent = `${pct >= 0 ? '+' : ''}${pct}%`;
    deltaEl.className = `micro-delta ${pct >= 0 ? 'positive' : 'warn'}`;

    renderHistoryList(sorted);
    updateChart(sorted);
  }

  function renderHistoryList(sorted) {
    const list = document.getElementById('history-list');
    document.getElementById('history-count').textContent = `${sorted.length} logs`;
    list.innerHTML = '';

    for (const session of [...sorted].reverse().slice(0, 8)) {
      const card = document.createElement('article');
      card.className = 'history-card';
      const rowsHtml = session.entries
        .map((e) => {
          const setsText = e.sets.map((s) => `${s.w}×${s.r}`).join('  ');
          return `<div class="history-row"><span class="history-ex-name">${e.name}</span><span class="history-ex-sets">${setsText}</span></div>`;
        })
        .join('');
      const noteHtml = session.note ? `<div class="history-note">${session.note}</div>` : '';
      card.innerHTML = `
        <div class="history-top">
          <span class="history-date">${session.date}</span>
          <span class="history-split">${SPLIT_META[session.split]?.short || session.split}</span>
        </div>
        <div class="history-rows">${rowsHtml}</div>
        ${noteHtml}
      `;
      list.appendChild(card);
    }
  }

  function getSeriesForMetric(sorted, metric) {
    if (metric === 'volume') {
      return sorted.map((s) => ({
        label: s.date.slice(5).replace('-', '.'),
        value: Math.round(calcSessionVolume(s))
      }));
    }

    const pts = [];
    for (const s of sorted) {
      const entry = s.entries.find((e) => e.key === metric);
      if (entry && entry.sets.length) {
        const maxW = Math.max(...entry.sets.map((set) => set.w));
        pts.push({ label: s.date.slice(5).replace('-', '.'), value: maxW });
      }
    }
    return pts;
  }

  function buildSmoothPath(points) {
    if (!points.length) return '';
    if (points.length === 1) return `M ${points[0].x} ${points[0].y}`;
    let d = `M ${points[0].x.toFixed(2)} ${points[0].y.toFixed(2)}`;
    for (let i = 0; i < points.length - 1; i++) {
      const p0 = points[i];
      const p1 = points[i + 1];
      const cx = (p0.x + p1.x) / 2;
      d += ` C ${cx.toFixed(2)} ${p0.y.toFixed(2)}, ${cx.toFixed(2)} ${p1.y.toFixed(2)}, ${p1.x.toFixed(2)} ${p1.y.toFixed(2)}`;
    }
    return d;
  }

  function updateChart(sorted) {
    const series = getSeriesForMetric(sorted, state.chartMetric);
    const w = 320;
    const h = 128;
    const padX = 12;
    const padY = 16;

    if (!series.length) return;

    const vals = series.map((s) => s.value);
    const min = Math.min(...vals);
    const max = Math.max(...vals);
    const span = max - min || 1;

    const targetPoints = series.map((s, idx) => {
      const x = series.length === 1 ? w / 2 : padX + (idx / (series.length - 1)) * (w - padX * 2);
      const y = h - padY - ((s.value - min) / span) * (h - padY * 2);
      return { x, y, value: s.value, label: s.label };
    });

    const peak = targetPoints.reduce((best, p) => (p.value > best.value ? p : best), targetPoints[0]);
    document.getElementById('chart-peak-label').textContent = `Peak: ${peak.value} kg (${peak.label})`;

    const xLabels = document.getElementById('chart-x-labels');
    const first = series[0]?.label || '';
    const mid = series[Math.floor(series.length / 2)]?.label || '';
    const last = series[series.length - 1]?.label || '';
    xLabels.innerHTML = `<span>${first}</span><span>${mid}</span><span>${last}</span>`;

    const fromPoints = state.currentPoints.length === targetPoints.length
      ? state.currentPoints
      : targetPoints.map((p) => ({ ...p, y: h - padY }));

    const duration = 250;
    const start = performance.now();

    function frame(now) {
      const t = Math.min(1, (now - start) / duration);
      const eased = 1 - Math.pow(1 - t, 3);
      const interp = targetPoints.map((tp, i) => ({
        x: fromPoints[i].x + (tp.x - fromPoints[i].x) * eased,
        y: fromPoints[i].y + (tp.y - fromPoints[i].y) * eased
      }));

      const lineD = buildSmoothPath(interp);
      const areaD = `${lineD} L ${interp[interp.length - 1].x.toFixed(2)} ${h} L ${interp[0].x.toFixed(2)} ${h} Z`;
      document.getElementById('chart-line').setAttribute('d', lineD);
      document.getElementById('chart-area').setAttribute('d', areaD);

      const peakIdx = targetPoints.indexOf(peak);
      const curPeak = interp[peakIdx];
      document.getElementById('chart-peak-dot').setAttribute('cx', curPeak.x.toFixed(2));
      document.getElementById('chart-peak-dot').setAttribute('cy', curPeak.y.toFixed(2));
      document.getElementById('chart-stem').setAttribute('x1', curPeak.x.toFixed(2));
      document.getElementById('chart-stem').setAttribute('x2', curPeak.x.toFixed(2));
      document.getElementById('chart-stem').setAttribute('y1', curPeak.y.toFixed(2));

      if (t < 1) {
        requestAnimationFrame(frame);
      } else {
        state.currentPoints = targetPoints;
      }
    }

    requestAnimationFrame(frame);
  }

  // Event Wiring
  document.querySelectorAll('.tab-btn').forEach((btn) => {
    btn.addEventListener('click', () => switchScreen(btn.dataset.screen));
  });

  document.querySelectorAll('.split-chip').forEach((btn) => {
    btn.addEventListener('click', () => {
      state.selectedSplit = btn.dataset.split;
      renderToday();
    });
  });

  document.getElementById('btn-start-workout').addEventListener('click', () => {
    switchScreen('log');
  });

  document.getElementById('log-exercise-select').addEventListener('change', (e) => {
    state.selectedExerciseKey = e.target.value;
    const plan = buildPlanForSplit(state.sessions, state.selectedSplit);
    syncInputsToSelectedExercise(plan);
  });

  document.getElementById('w-minus').addEventListener('click', () => {
    const input = document.getElementById('input-weight');
    const step = parseFloat(input.step) || 2.5;
    animateInputValue(input, Math.max(0, roundWeight(parseFloat(input.value || 0) - step)), 1);
  });

  document.getElementById('w-plus').addEventListener('click', () => {
    const input = document.getElementById('input-weight');
    const step = parseFloat(input.step) || 2.5;
    animateInputValue(input, roundWeight(parseFloat(input.value || 0) + step), 1);
  });

  document.getElementById('r-minus').addEventListener('click', () => {
    const input = document.getElementById('input-reps');
    const val = Math.max(1, parseInt(input.value || 8, 10) - 1);
    animateInputValue(input, val, 0);
    syncRepChips(val);
  });

  document.getElementById('r-plus').addEventListener('click', () => {
    const input = document.getElementById('input-reps');
    const val = parseInt(input.value || 8, 10) + 1;
    animateInputValue(input, val, 0);
    syncRepChips(val);
  });

  document.querySelectorAll('.rep-chip').forEach((btn) => {
    btn.addEventListener('click', () => {
      const val = parseInt(btn.dataset.rep, 10);
      animateInputValue(document.getElementById('input-reps'), val, 0);
      syncRepChips(val);
    });
  });

  document.querySelectorAll('.note-chip').forEach((btn) => {
    btn.addEventListener('click', () => {
      const already = btn.classList.contains('active');
      document.querySelectorAll('.note-chip').forEach((b) => b.classList.remove('active'));
      if (!already) {
        btn.classList.add('active');
        state.selectedNoteTag = btn.dataset.note;
      } else {
        state.selectedNoteTag = '';
      }
    });
  });

  document.getElementById('btn-add-set').addEventListener('click', () => {
    const select = document.getElementById('log-exercise-select');
    const key = select.value;
    const name = select.options[select.selectedIndex].textContent;
    const w = parseFloat(document.getElementById('input-weight').value);
    const r = parseInt(document.getElementById('input-reps').value, 10);
    if (Number.isNaN(w) || Number.isNaN(r) || r <= 0) return;

    addSetToDraft(key, name, w, r, state.selectedNoteTag);
    showToast(`Logged: ${w}×${r}`);
    if (!state.restTimer.running) toggleRestTimer();
  });

  document.getElementById('btn-parse-compact').addEventListener('click', () => {
    const input = document.getElementById('compact-input');
    const sets = parseCompactSets(input.value);
    if (!sets.length) {
      showToast('Could not parse sets');
      return;
    }
    const select = document.getElementById('log-exercise-select');
    const key = select.value;
    const name = select.options[select.selectedIndex].textContent;
    sets.forEach((s) => addSetToDraft(key, name, s.w, s.r, state.selectedNoteTag));
    input.value = '';
    showToast(`Added ${sets.length} sets`);
  });

  document.getElementById('rest-timer-pill').addEventListener('click', toggleRestTimer);

  document.getElementById('btn-copy-markdown').addEventListener('click', async () => {
    if (!state.draftEntries.length) {
      showToast('Log at least one set first');
      return;
    }
    const md = formatLogMarkdown({
      date: todayISO(),
      split: state.selectedSplit,
      note: '',
      entries: state.draftEntries
    });
    try {
      await navigator.clipboard.writeText(md);
      showToast('Copied in log.md format');
    } catch {
      showToast('Clipboard unavailable');
    }
  });

  document.getElementById('btn-save-session').addEventListener('click', () => {
    if (!state.draftEntries.length) {
      showToast('No sets to save');
      return;
    }
    const session = {
      id: `${todayISO()}-${Date.now()}`,
      date: todayISO(),
      split: state.selectedSplit,
      note: '',
      entries: state.draftEntries
    };
    state.sessions.push(session);
    saveSessions();
    state.draftEntries = [];
    saveDraft();
    state.selectedSplit = getNextSplit(state.sessions);
    showToast('Workout saved');
    switchScreen('progress');
  });

  document.getElementById('chart-metric-select').addEventListener('change', (e) => {
    state.chartMetric = e.target.value;
    const sorted = [...state.sessions].sort((a, b) => a.date.localeCompare(b.date));
    updateChart(sorted);
  });

  // Service Worker Registration (HTTP/HTTPS only)
  if ('serviceWorker' in navigator && location.protocol.startsWith('http')) {
    window.addEventListener('load', () => {
      navigator.serviceWorker.register('./sw.js').catch(() => {});
    });
  }

  // Initial render
  renderToday();
})();
