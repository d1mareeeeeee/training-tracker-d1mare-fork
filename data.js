// Workout plan, progression rules, and session helpers
(function (global) {
  const SPLIT_ORDER = ['chest+biceps', 'back+triceps', 'legs+shoulders'];

  const SPLIT_META = {
    'chest+biceps': {
      id: 'chest+biceps',
      short: 'Chest + Biceps',
      ruleNote: '4×8 compounds · 3×8 isolation · +2.5 kg on clean sets.',
      exercises: [
        { key: 'bench_flat', name: 'Flat Bench Press', type: 'compound', targetSets: 4, targetReps: 8, step: 2.5 },
        { key: 'bench_incline', name: 'Incline Bench Press', type: 'compound', targetSets: 4, targetReps: 8, step: 2.5 },
        { key: 'biceps_bar', name: 'Standing Barbell Curl', type: 'isolation', targetSets: 3, targetReps: 8, step: 2.5 },
        { key: 'hammers', name: 'Hammer Curls', type: 'isolation', targetSets: 3, targetReps: 8, step: 2 }
      ]
    },
    'back+triceps': {
      id: 'back+triceps',
      short: 'Back + Triceps',
      ruleNote: '4×8 compounds · 3×8 isolation · Focus on clean form.',
      exercises: [
        { key: 'row_waist', name: 'Seated Cable Row', type: 'compound', targetSets: 4, targetReps: 8, step: 2.5 },
        { key: 'row_shoulders', name: 'High Row Machine', type: 'compound', targetSets: 4, targetReps: 8, step: 2.5 },
        { key: 'french_press', name: 'Dumbbell French Press', type: 'isolation', targetSets: 4, targetReps: 8, step: 2 },
        { key: 'triceps_pushdown', name: 'Triceps Pushdown', type: 'isolation', targetSets: 3, targetReps: 8, step: 2.5 },
        { key: 'abs_plate', name: 'Weighted Plate Abs', type: 'isolation', targetSets: 4, targetReps: 8, step: 2.5 }
      ]
    },
    'legs+shoulders': {
      id: 'legs+shoulders',
      short: 'Legs + Shoulders',
      ruleNote: '4×8 squat · 3×8 accessories · Squat depth beats weight.',
      exercises: [
        { key: 'squat', name: 'Barbell Squat', type: 'compound', targetSets: 4, targetReps: 8, step: 2.5 },
        { key: 'leg_curl', name: 'Lying Leg Curl', type: 'isolation', targetSets: 3, targetReps: 8, step: 5 },
        { key: 'calf_raise', name: 'Calf Raise', type: 'isolation', targetSets: 3, targetReps: 8, step: 10, unit: 'lb' },
        { key: 'lateral_raise', name: 'Dumbbell Lateral Raise', type: 'isolation', targetSets: 3, targetReps: 8, step: 2 },
        { key: 'bench_row', name: 'Chest-Supported Row', type: 'isolation', targetSets: 3, targetReps: 8, step: 2 }
      ]
    }
  };

  const INITIAL_SESSIONS = [];

  function getNextSplit(sessions) {
    if (!sessions.length) return SPLIT_ORDER[0];
    const sorted = [...sessions].sort((a, b) => a.date.localeCompare(b.date));
    const last = sorted[sorted.length - 1];
    const idx = SPLIT_ORDER.indexOf(last.split);
    return idx === -1 ? SPLIT_ORDER[0] : SPLIT_ORDER[(idx + 1) % SPLIT_ORDER.length];
  }

  function getLastSessionForSplit(sessions, split) {
    const matches = sessions
      .filter((s) => s.split === split)
      .sort((a, b) => a.date.localeCompare(b.date));
    return matches[matches.length - 1] || null;
  }

  function roundWeight(val) {
    return Math.round(val * 10) / 10;
  }

  function buildPlanForSplit(sessions, split) {
    const meta = SPLIT_META[split];
    const prevSession = getLastSessionForSplit(sessions, split);

    const items = meta.exercises.map((ex) => {
      const prevEntry = prevSession?.entries.find((e) => e.key === ex.key || e.name === ex.name);
      if (!prevEntry || !prevEntry.sets.length) {
        return {
          ...ex,
          prevDate: null,
          prevSummary: 'No prior log',
          prevWeight: null,
          targetWeight: 20,
          status: 'new',
          rationale: 'Baseline start'
        };
      }

      const sets = prevEntry.sets;
      const weights = sets.map((s) => s.w);
      const minReps = Math.min(...sets.map((s) => s.r));
      const minWeight = Math.min(...weights);
      const lastWeight = weights[weights.length - 1];
      const maxWeight = Math.max(...weights);
      const noteText = (prevEntry.note || '').toLowerCase();
      const hadFormReset = noteText.includes('deload') || noteText.includes('dropped') || noteText.includes('form') || noteText.includes('shallow');
      const hadFatigue = noteText.includes('poor sleep');
      const hadWeightDrop = minWeight < maxWeight;
      const allClean =
        sets.length >= ex.targetSets &&
        minReps >= ex.targetReps &&
        !hadWeightDrop &&
        !hadFormReset &&
        !hadFatigue &&
        !noteText.includes('cheating');

      let targetWeight = lastWeight;
      let status = 'hold';
      let rationale = 'Lock in form';

      if (noteText.includes('shallow')) {
        targetWeight = Math.max(0, roundWeight(lastWeight - ex.step));
        status = 'reset';
        rationale = 'Drop for depth';
      } else if (hadFormReset) {
        targetWeight = lastWeight;
        status = 'hold';
        rationale = 'Hold after deload';
      } else if (hadFatigue) {
        targetWeight = maxWeight;
        status = 'hold';
        rationale = 'Hold (poor sleep)';
      } else if (allClean) {
        targetWeight = roundWeight(lastWeight + ex.step);
        status = 'up';
        rationale = `+${ex.step} ${ex.unit || 'kg'} (clean ×${ex.targetReps})`;
      } else {
        targetWeight = maxWeight;
        status = 'hold';
        rationale = `Complete ${ex.targetSets}×${ex.targetReps}`;
      }

      return {
        ...ex,
        prevDate: prevSession.date,
        prevSummary: sets.map((s) => `${s.w}×${s.r}`).join(', '),
        prevWeight: lastWeight,
        prevNote: prevEntry.note || '',
        targetWeight,
        status,
        rationale
      };
    });

    return { meta, prevSession, items };
  }

  // Compact parser: "75 8 8 70 8 8" -> [{w:75,r:8},{w:75,r:8},{w:70,r:8},{w:70,r:8}]
  function parseCompactSets(raw) {
    const tokens = raw
      .trim()
      .replace(/,/g, ' ')
      .split(/\s+/)
      .filter(Boolean);
    if (!tokens.length) return [];

    const sets = [];
    let currentWeight = null;

    for (let i = 0; i < tokens.length; i++) {
      const tok = tokens[i];
      const lower = tok.toLowerCase();
      if (lower.includes('x') || lower.includes('*')) {
        const parts = lower.replace('*', 'x').split('x');
        if (parts.length !== 2) continue;
        const w = parseFloat(parts[0]);
        const r = parseInt(parts[1], 10);
        if (!Number.isNaN(w) && w >= 0 && !Number.isNaN(r) && r > 0) {
          currentWeight = w;
          sets.push({ w, r });
        }
        continue;
      }

      const num = parseFloat(tok);
      if (Number.isNaN(num) || num < 0) continue;

      const lastReps = sets.length > 0 ? sets[sets.length - 1].r : 0;
      const hasNext = i + 1 < tokens.length;
      if (currentWeight === null) {
        currentWeight = num;
      } else if (
        tok.includes('.') ||
        num > 30 ||
        (sets.length > 0 && hasNext && (
          (num >= 20 && num > lastReps) ||
          (num >= 12 && currentWeight >= 12 && num >= lastReps + 4 && Math.abs(num - currentWeight) <= 10)
        ))
      ) {
        currentWeight = num;
      } else {
        const r = Math.round(num);
        if (r > 0) {
          sets.push({ w: currentWeight, r });
        }
      }
    }

    return sets;
  }

  function calcSessionVolume(session) {
    return session.entries.reduce((sum, entry) => {
      const factor = entry.key === 'calf_raise' ? 0.4536 : 1;
      const entryVol = entry.sets.reduce((s, set) => s + set.w * factor * set.r, 0);
      return sum + entryVol;
    }, 0);
  }

  function formatLogMarkdown(session) {
    const headerNote = session.note ? ` (${session.note})` : '';
    const lines = [`## ${session.date} — ${session.split}${headerNote}`, ''];
    for (const entry of session.entries) {
      if (!entry.sets.length) continue;
      const setsText = entry.sets.map((s) => `${s.w}x${s.r}`).join(', ');
      const noteText = entry.note ? ` (${entry.note})` : '';
      lines.push(`**${entry.name}:** ${setsText}${noteText}`);
    }
    return lines.join('\n');
  }

  global.TrackerData = {
    SPLIT_ORDER,
    SPLIT_META,
    INITIAL_SESSIONS,
    getNextSplit,
    getLastSessionForSplit,
    buildPlanForSplit,
    parseCompactSets,
    calcSessionVolume,
    formatLogMarkdown,
    roundWeight
  };
})(window);
