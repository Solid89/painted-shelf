// Daily picture and streak, as a model that can be tested here.
// source/Sources/Daily.swift is a line-for-line port. Keep the two in step. See docs/DAILY.md.
// Days are the player's LOCAL calendar days, as "YYYY-MM-DD" strings. No server, so the same day gives the same
// picture on every device (it only depends on the date and the list of playable pages).
const dayNumber = key => Math.floor(Date.UTC(+key.slice(0, 4), +key.slice(5, 7) - 1, +key.slice(8, 10)) / 86400000);
const keyOf = n => new Date(n * 86400000).toISOString().slice(0, 10);

// ids: playable page ids in catalog order. One page a day, rotating through all of them.
const pick = (ids, key) => ids.length ? ids[((dayNumber(key) % ids.length) + ids.length) % ids.length] : null;

// done: day keys finished ON THE DAY (these build the streak). archive: day keys finished later from the calendar
// (free catch-up: they count toward the total and the calendar, never the streak). Dates after today are ignored.
// Streak freeze (Kelly, Dec 31: one forgiven day, earnable, no currency): finishing a 7-day streak earns one freeze
// (hold at most 1). A freeze quietly covers ONE missed day; a second missed day in a row ends the streak.
// Everything is worked out from the day lists, so two devices that merge their lists agree without extra state.
function stats(done, today, archive = []) {
  const t = dayNumber(today), live = new Set(done.map(dayNumber).filter(n => n <= t));
  const all = new Set([...live, ...archive.map(dayNumber).filter(n => n <= t)]);
  let cur = 0, best = 0, freeze = 0, earned = 0, used = 0;
  if (live.size) for (let d = Math.min(...live); d <= t; d++) {
    if (live.has(d)) { cur++; best = Math.max(best, cur); if (cur % 7 === 0 && freeze === 0) { freeze = 1; earned++; } }
    else if (d === t) { /* today is still open: nothing is lost until midnight */ }
    else if (cur > 0) { if (freeze === 1) { freeze = 0; used++; } else cur = 0; }   // a missed day: covered once, else the streak ends
  }
  return { current: cur, best, total: all.size, doneToday: live.has(t), freeze, earned, used };
}
const merge = (a, b) => [...new Set([...(a || []), ...(b || [])])].sort();   // finished days only ever grow

// Game Center (docs/GAME-CENTER.md #15-17).
function achievements(done, today, archive = []) {
  const s = stats(done, today, archive), pct = (n, g) => Math.min(100, Math.floor(n / g * 100));
  return { 'ps.ach.daily_starter': pct(s.best, 7), 'ps.ach.thirty_days': pct(s.best, 30), 'ps.ach.hundred_dailies': pct(s.total, 100) };
}
module.exports = { dayNumber, keyOf, pick, stats, merge, achievements };

// Archive calendar: every day from the first day the game was opened up to today can be played, free, any time.
const archiveDays = (firstDay, today) => { const out = []; for (let n = dayNumber(firstDay); n <= dayNumber(today); n++) out.push(keyOf(n)); return out; };
module.exports.archiveDays = archiveDays;
