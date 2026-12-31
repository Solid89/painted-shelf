// Daily picture and streak, as a model that can be tested here.
// source/Sources/Daily.swift is a line-for-line port. Keep the two in step. See docs/DAILY.md.
// Days are the player's LOCAL calendar days, as "YYYY-MM-DD" strings. No server, so the same day gives the same
// picture on every device (it only depends on the date and the list of playable pages).
const dayNumber = key => Math.floor(Date.UTC(+key.slice(0, 4), +key.slice(5, 7) - 1, +key.slice(8, 10)) / 86400000);
const keyOf = n => new Date(n * 86400000).toISOString().slice(0, 10);

// ids: playable page ids in catalog order. One page a day, rotating through all of them.
const pick = (ids, key) => ids.length ? ids[((dayNumber(key) % ids.length) + ids.length) % ids.length] : null;

// done: array of finished day keys. Dates after today are ignored (a clock set forward can't build a streak).
function stats(done, today) {
  const days = new Set(done.filter(k => dayNumber(k) <= dayNumber(today)).map(dayNumber));
  const t = dayNumber(today);
  let cur = 0, n = days.has(t) ? t : t - 1;            // today not done yet: the streak is still alive until midnight
  while (days.has(n)) { cur++; n--; }
  let best = 0, run = 0, prev = null;
  for (const d of [...days].sort((a, b) => a - b)) { run = prev !== null && d === prev + 1 ? run + 1 : 1; best = Math.max(best, run); prev = d; }
  return { current: cur, best, total: days.size, doneToday: days.has(t) };
}
const merge = (a, b) => [...new Set([...(a || []), ...(b || [])])].sort();   // finished days only ever grow

// Game Center (docs/GAME-CENTER.md #15-17).
function achievements(done, today) {
  const s = stats(done, today), pct = (n, g) => Math.min(100, Math.floor(n / g * 100));
  return { 'ps.ach.daily_starter': pct(s.best, 7), 'ps.ach.thirty_days': pct(s.best, 30), 'ps.ach.hundred_dailies': pct(s.total, 100) };
}
module.exports = { dayNumber, keyOf, pick, stats, merge, achievements };
