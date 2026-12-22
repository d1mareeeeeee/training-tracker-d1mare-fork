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
  const REST_DURATION_MS = 90000;
  const inputAnimFrames = new WeakMap();
  const numericAnimFrames = new WeakMap();
  let chartAnimFrame = null;

  const initialDraft = loadDraft();
  const state = {
    sessions: loadSessions(),
    activeScreen: 'today',
    selectedSplit: null,
    draftSplit: initialDraft.split,
    selectedExerciseKey: null,
    selectedExerciseStep: 2.5,
    selectedNoteTag: '',
    draftEntries: initialDraft.entries,
    chartMetric: 'volume',
    currentPoints: [],
    showAllHistory: false,
    restTimer: { running: false, endTime: null, remaining: 90, intervalId: null }
  };

  state.selectedSplit = state.draftSplit || getNextSplit(state.sessions);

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
    try {
      localStorage.setItem(STORAGE_SESSIONS, JSON.stringify(state.sessions));
    } catch {
      showToast('Storage unavailable');
    }
  }

  function loadDraft() {
    try {
      const raw = localStorage.getItem(STORAGE_DRAFT);
      if (raw) {
        const parsed = JSON.parse(raw);
        if (Array.isArray(parsed)) {
          return { split: null, entries: parsed };
        }
        if (parsed && Array.isArray(parsed.entries)) {
          return {
            split: parsed.split && SPLIT_META[parsed.split] ? parsed.split : null,
            entries: parsed.entries
          };
        }
      }
    } catch {}
    return { split: null, entries: [] };
  }

  function saveDraft() {
    if (!state.draftEntries.length) {
      state.draftSplit = null;
    }
    try {
      localStorage.setItem(
        STORAGE_DRAFT,
        JSON.stringify({ split: state.draftSplit, entries: state.draftEntries })
      );
    } catch {
      showToast('Storage unavailable');
    }
  }

  function showToast(msg) {
    const el = document.getElementById('toast');
    el.textContent = msg;
    el.classList.add('show');
    clearTimeout(showToast._t);
    showToast._t = setTimeout(() => el.classList.remove('show'), 2200);
  }

  function animateNumeric(el, fromVal, toVal, decimals, suffix) {
    const prevFrame = numericAnimFrames.get(el);
    if (prevFrame) {
      cancelAnimationFrame(prevFrame);
      numericAnimFrames.delete(el);
    }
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
      if (t < 1) {
        numericAnimFrames.set(el, requestAnimationFrame(step));
      } else {
        numericAnimFrames.delete(el);
      }
    }
    numericAnimFrames.set(el, requestAnimationFrame(step));
  }

  function animateInputValue(input, targetVal, decimals) {
    const prevFrame = inputAnimFrames.get(input);
    if (prevFrame) {
      cancelAnimationFrame(prevFrame);
      inputAnimFrames.delete(input);
    }
    input.dataset.targetValue = String(targetVal);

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
        inputAnimFrames.set(input, requestAnimationFrame(step));
      } else {
        input.value = targetVal;
        inputAnimFrames.delete(input);
      }
    }
    inputAnimFrames.set(input, requestAnimationFrame(step));
  }

  function readLogicalInputValue(input, fallback) {
    if (input.dataset.targetValue !== undefined && input.dataset.targetValue !== '') {
      const target = parseFloat(input.dataset.targetValue);
      if (!Number.isNaN(target)) return target;
    }
    const parsed = parseFloat(input.value);
    return Number.isNaN(parsed) ? fallback : parsed;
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
    return Math.round((b - a) / 86400000);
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

    const sorted = [...state.sessions].sort((a, b) => a.date.localeCompare(b.date));
    const lastOverall = [...sorted].reverse().find((s) => daysBetween(s.date, today) >= 0);
    const daysPill = document.getElementById('hero-days-pill');
    if (!lastOverall) {
      daysPill.textContent = 'No logs yet';
      daysPill.className = 'micro-delta';
    } else {
      const daysGap = daysBetween(lastOverall.date, today);
      daysPill.textContent = daysGap === 0 ? 'Trained today' : `${daysGap}d rest`;
      daysPill.className = `micro-delta ${daysGap >= 2 ? 'positive' : 'warn'}`;
    }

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

      const left = document.createElement('div');
      const nameEl = document.createElement('div');
      nameEl.className = 'exercise-name';
      nameEl.textContent = item.name;
      const prevEl = document.createElement('div');
      prevEl.className = 'exercise-prev';
      prevEl.textContent = `${item.prevSummary}${item.prevNote ? ` · ${item.prevNote}` : ''}`;
      left.append(nameEl, prevEl);

      const right = document.createElement('div');
      right.className = 'exercise-target';
      const weightEl = document.createElement('div');
      weightEl.className = 'target-weight tabular-nums';
      weightEl.textContent = `${item.targetWeight} ${unit}`;
      const setsEl = document.createElement('div');
      setsEl.className = 'target-sets';
      setsEl.textContent = `${item.targetSets}×${item.targetReps} · ${item.rationale}`;
      right.append(weightEl, setsEl);

      card.append(left, right);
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
    state.selectedExerciseStep = item.step || 2.5;
    document.getElementById('weight-unit-label').textContent = unit;
    const wInput = document.getElementById('input-weight');
    const rInput = document.getElementById('input-reps');
    wInput.step = 'any';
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
    if (state.draftEntries.length > 0 && state.draftSplit && state.draftSplit !== state.selectedSplit) {
      const currentName = SPLIT_META[state.draftSplit]?.short || state.draftSplit;
      const nextName = SPLIT_META[state.selectedSplit]?.short || state.selectedSplit;
      if (!confirm(`Replace existing ${currentName} draft with ${nextName}?`)) {
        return false;
      }
      state.draftEntries = [];
      state.draftSplit = state.selectedSplit;
    } else if (!state.draftEntries.length) {
      state.draftSplit = state.selectedSplit;
    }
    let entry = state.draftEntries.find((e) => e.key === key);
    if (!entry) {
      entry = { key, name, sets: [], note: '' };
      state.draftEntries.push(entry);
    }
    entry.sets.push({ w, r });
    if (note && note !== 'clean') {
      const existing = entry.note ? entry.note.split(', ').filter(Boolean) : [];
      if (!existing.includes(note)) {
        existing.push(note);
        entry.note = existing.join(', ');
      }
    }
    saveDraft();
    renderDraftSets();
    return true;
  }

  function renderDraftSets() {
    const list = document.getElementById('draft-sets-list');
    list.innerHTML = '';

    if (!state.draftEntries.length) {
      const empty = document.createElement('div');
      empty.className = 'mono-muted';
      empty.style.padding = '8px 4px';
      empty.textContent = 'No sets logged yet.';
      list.appendChild(empty);
      return;
    }

    state.draftEntries.forEach((entry, idx) => {
      const row = document.createElement('div');
      row.className = 'draft-item';
      const setsText = entry.sets.map((s) => `${s.w}×${s.r}`).join(', ');

      const info = document.createElement('div');
      const nameEl = document.createElement('div');
      nameEl.className = 'draft-item-name';
      nameEl.textContent = entry.name;
      const setsEl = document.createElement('div');
      setsEl.className = 'draft-item-sets';
      setsEl.textContent = `${setsText}${entry.note ? ` (${entry.note})` : ''}`;
      info.append(nameEl, setsEl);

      const delBtn = document.createElement('button');
      delBtn.type = 'button';
      delBtn.className = 'draft-del';
      delBtn.setAttribute('aria-label', 'Remove');
      delBtn.textContent = '×';
      delBtn.addEventListener('click', () => {
        state.draftEntries.splice(idx, 1);
        saveDraft();
        renderDraftSets();
      });

      row.append(info, delBtn);
      list.appendChild(row);
    });
  }

  // Rest Timer (wall-clock based so backgrounding Safari does not drift)
  function updateRestTimerDisplay() {
    const pill = document.getElementById('rest-timer-pill');
    const display = document.getElementById('rest-timer-display');
    if (!state.restTimer.running || !state.restTimer.endTime) return;

    const remaining = Math.max(0, Math.ceil((state.restTimer.endTime - Date.now()) / 1000));
    state.restTimer.remaining = remaining;
    if (remaining <= 0) {
      clearInterval(state.restTimer.intervalId);
      state.restTimer.intervalId = null;
      state.restTimer.running = false;
      state.restTimer.endTime = null;
      pill.classList.remove('running');
      display.textContent = 'Ready';
      showToast('90s rest complete');
    } else {
      display.textContent = `${remaining}s`;
    }
  }

  function toggleRestTimer() {
    const pill = document.getElementById('rest-timer-pill');
    const display = document.getElementById('rest-timer-display');

    if (state.restTimer.running) {
      clearInterval(state.restTimer.intervalId);
      state.restTimer.intervalId = null;
      state.restTimer.running = false;
      state.restTimer.endTime = null;
      state.restTimer.remaining = 90;
      pill.classList.remove('running');
      display.textContent = '90s';
      return;
    }

    state.restTimer.running = true;
    state.restTimer.endTime = Date.now() + REST_DURATION_MS;
    state.restTimer.remaining = 90;
    pill.classList.add('running');
    display.textContent = '90s';

    state.restTimer.intervalId = setInterval(updateRestTimerDisplay, 250);
  }

  // SCREEN 3: PROGRESS & HAIRLINE SVG CURVE
  function renderProgress() {
    const sorted = [...state.sessions].sort((a, b) => a.date.localeCompare(b.date));
    const today = todayISO();
    const weekCount = sorted.filter((s) => {
      const d = daysBetween(s.date, today);
      return d >= 0 && d < 7;
    }).length;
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

    const reversed = [...sorted].reverse();
    const visible = state.showAllHistory ? reversed : reversed.slice(0, 8);

    for (const session of visible) {
      const card = document.createElement('article');
      card.className = 'history-card';

      const top = document.createElement('div');
      top.className = 'history-top';

      const meta = document.createElement('div');
      meta.className = 'history-meta';
      const dateEl = document.createElement('span');
      dateEl.className = 'history-date';
      dateEl.textContent = session.date;
      const splitEl = document.createElement('span');
      splitEl.className = 'history-split';
      splitEl.textContent = SPLIT_META[session.split]?.short || session.split;
      meta.append(dateEl, splitEl);

      const delBtn = document.createElement('button');
      delBtn.type = 'button';
      delBtn.className = 'draft-del history-del';
      delBtn.setAttribute('aria-label', 'Delete workout');
      delBtn.textContent = '×';
      delBtn.addEventListener('click', () => {
        if (!confirm(`Delete workout from ${session.date}?`)) return;
        state.sessions = state.sessions.filter((s) => s.id !== session.id);
        saveSessions();
        showToast('Workout deleted');
        renderProgress();
      });

      top.append(meta, delBtn);
      card.appendChild(top);

      const rowsWrap = document.createElement('div');
      rowsWrap.className = 'history-rows';
      for (const e of session.entries) {
        const row = document.createElement('div');
        row.className = 'history-row';
        const exName = document.createElement('span');
        exName.className = 'history-ex-name';
        exName.textContent = e.name;
        const exSets = document.createElement('span');
        exSets.className = 'history-ex-sets';
        exSets.textContent = e.sets.map((s) => `${s.w}×${s.r}`).join('  ');
        row.append(exName, exSets);
        rowsWrap.appendChild(row);
      }
      card.appendChild(rowsWrap);

      if (session.note) {
        const noteEl = document.createElement('div');
        noteEl.className = 'history-note';
        noteEl.textContent = session.note;
        card.appendChild(noteEl);
      }

      list.appendChild(card);
    }

    if (reversed.length > 8) {
      const toggleBtn = document.createElement('button');
      toggleBtn.type = 'button';
      toggleBtn.className = 'btn-ghost history-toggle';
      toggleBtn.textContent = state.showAllHistory ? 'Show recent 8' : `Show all (${reversed.length})`;
      toggleBtn.addEventListener('click', () => {
        state.showAllHistory = !state.showAllHistory;
        renderHistoryList(sorted);
      });
      list.appendChild(toggleBtn);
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
    const metricSelect = document.getElementById('chart-metric-select');
    const selectedOption = metricSelect.options[metricSelect.selectedIndex];
    const chartTitle = state.chartMetric === 'volume'
      ? 'Session Volume'
      : (selectedOption ? selectedOption.textContent : 'Exercise Progress');
    document.getElementById('chart-title').textContent = chartTitle;

    const lineEl = document.getElementById('chart-line');
    const areaEl = document.getElementById('chart-area');
    const peakDotEl = document.getElementById('chart-peak-dot');
    const stemEl = document.getElementById('chart-stem');
    const peakLabelEl = document.getElementById('chart-peak-label');
    const xLabels = document.getElementById('chart-x-labels');

    const series = getSeriesForMetric(sorted, state.chartMetric);
    const w = 320;
    const h = 128;
    const padX = 12;
    const padY = 16;

    if (chartAnimFrame !== null) {
      cancelAnimationFrame(chartAnimFrame);
      chartAnimFrame = null;
    }

    if (!series.length) {
      lineEl.setAttribute('d', '');
      areaEl.setAttribute('d', '');
      peakDotEl.setAttribute('visibility', 'hidden');
      stemEl.setAttribute('visibility', 'hidden');
      peakLabelEl.textContent = 'No data yet';
      xLabels.innerHTML = '';
      state.currentPoints = [];
      return;
    }

    peakDotEl.setAttribute('visibility', 'visible');
    stemEl.setAttribute('visibility', 'visible');

    const vals = series.map((s) => s.value);
    const min = Math.min(...vals);
    const max = Math.max(...vals);
    const rawSpan = max - min;

    const targetPoints = series.map((s, idx) => {
      const x = series.length === 1 ? w / 2 : padX + (idx / (series.length - 1)) * (w - padX * 2);
      const y = rawSpan === 0 ? h / 2 : h - padY - ((s.value - min) / rawSpan) * (h - padY * 2);
      return { x, y, value: s.value, label: s.label };
    });

    const peak = targetPoints.reduce((best, p) => (p.value > best.value ? p : best), targetPoints[0]);
    peakLabelEl.textContent = `Peak: ${peak.value} kg (${peak.label})`;

    xLabels.innerHTML = '';
    const labels = series.length === 1
      ? [series[0].label]
      : [
          series[0].label,
          series[Math.floor(series.length / 2)].label,
          series[series.length - 1].label
        ];
    for (const label of labels) {
      const span = document.createElement('span');
      span.textContent = label;
      xLabels.appendChild(span);
    }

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
      const areaD = interp.length > 1
        ? `${lineD} L ${interp[interp.length - 1].x.toFixed(2)} ${h} L ${interp[0].x.toFixed(2)} ${h} Z`
        : '';
      lineEl.setAttribute('d', lineD);
      areaEl.setAttribute('d', areaD);

      const peakIdx = targetPoints.indexOf(peak);
      const curPeak = interp[peakIdx];
      peakDotEl.setAttribute('cx', curPeak.x.toFixed(2));
      peakDotEl.setAttribute('cy', curPeak.y.toFixed(2));
      stemEl.setAttribute('x1', curPeak.x.toFixed(2));
      stemEl.setAttribute('x2', curPeak.x.toFixed(2));
      stemEl.setAttribute('y1', curPeak.y.toFixed(2));

      if (t < 1) {
        chartAnimFrame = requestAnimationFrame(frame);
      } else {
        chartAnimFrame = null;
        state.currentPoints = targetPoints;
      }
    }

    chartAnimFrame = requestAnimationFrame(frame);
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

  document.getElementById('input-weight').addEventListener('input', (e) => {
    delete e.target.dataset.targetValue;
  });

  document.getElementById('input-reps').addEventListener('input', (e) => {
    delete e.target.dataset.targetValue;
    syncRepChips(parseInt(e.target.value, 10));
  });

  document.getElementById('w-minus').addEventListener('click', () => {
    const input = document.getElementById('input-weight');
    const step = state.selectedExerciseStep || 2.5;
    const current = readLogicalInputValue(input, 0);
    animateInputValue(input, Math.max(0, roundWeight(current - step)), 1);
  });

  document.getElementById('w-plus').addEventListener('click', () => {
    const input = document.getElementById('input-weight');
    const step = state.selectedExerciseStep || 2.5;
    const current = readLogicalInputValue(input, 0);
    animateInputValue(input, roundWeight(current + step), 1);
  });

  document.getElementById('r-minus').addEventListener('click', () => {
    const input = document.getElementById('input-reps');
    const current = readLogicalInputValue(input, 8);
    const val = Math.max(1, Math.round(current) - 1);
    animateInputValue(input, val, 0);
    syncRepChips(val);
  });

  document.getElementById('r-plus').addEventListener('click', () => {
    const input = document.getElementById('input-reps');
    const current = readLogicalInputValue(input, 8);
    const val = Math.round(current) + 1;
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
    const w = readLogicalInputValue(document.getElementById('input-weight'), NaN);
    const r = Math.round(readLogicalInputValue(document.getElementById('input-reps'), NaN));
    if (Number.isNaN(w) || w < 0 || Number.isNaN(r) || r <= 0) {
      showToast('Enter valid weight and reps');
      return;
    }

    if (!addSetToDraft(key, name, roundWeight(w), r, state.selectedNoteTag)) return;
    showToast(`Logged: ${roundWeight(w)}×${r}`);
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
    let added = 0;
    for (const s of sets) {
      if (!addSetToDraft(key, name, s.w, s.r, state.selectedNoteTag)) break;
      added++;
    }
    if (added > 0) {
      input.value = '';
      showToast(`Added ${added} sets`);
    }
  });

  document.getElementById('rest-timer-pill').addEventListener('click', toggleRestTimer);

  document.getElementById('btn-copy-markdown').addEventListener('click', async () => {
    if (!state.draftEntries.length) {
      showToast('Log at least one set first');
      return;
    }
    const md = formatLogMarkdown({
      date: todayISO(),
      split: state.draftSplit || state.selectedSplit,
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
      split: state.draftSplit || state.selectedSplit,
      note: '',
      entries: state.draftEntries
    };
    state.sessions.push(session);
    saveSessions();
    state.draftEntries = [];
    state.draftSplit = null;
    saveDraft();
    state.selectedSplit = getNextSplit(state.sessions);
    showToast('Workout saved');
    switchScreen('progress');
  });

  document.addEventListener('visibilitychange', () => {
    if (!document.hidden && state.restTimer.running) {
      updateRestTimerDisplay();
    }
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
