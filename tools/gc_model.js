// Game Center values (docs/GAME-CENTER.md) as a model that can be tested here.
// source/Sources/GameCenterReporter.swift is a line-for-line port. Keep the two in step.
// Only what the game can do today is worked out. Achievements for modes/features that don't exist yet
// (Seasons, Story, daily, postcards, favorites, mystery/twist/finale pages, Four Ways, Every Page) return nothing,
// so they are never reported until they are built.
const daily = require('./daily_model');
const BOOK_SIZE = 10;
// worlds: [{pages: [id|null x10]}]; finished: ["guided:window-cat", ...]; signed: {pageID: date} (Cozy).
function compute(worlds, finished, signed, dailyDone, today) {
  const guided = new Set(finished.filter(s => s.startsWith('guided:')).map(s => s.slice(7)));
  const booksDone = worlds.filter(w => w.pages.length === BOOK_SIZE && w.pages.every(id => id && guided.has(id))).length;
  const cozy = Object.keys(signed || {}).length;
  const pct = (n, goal) => Math.min(100, Math.floor(n / goal * 100));
  return {
    leaderboard: guided.size,
    achievements: {
      'ps.ach.first_wake': pct(guided.size, 1),
      'ps.ach.book_finished': pct(booksDone, 1),
      'ps.ach.three_books': pct(booksDone, 3),
      'ps.ach.whole_shelf': pct(booksDone, 8),
      'ps.ach.guided_hand': pct(guided.size, 10),
      'ps.ach.free_spirit': pct(cozy, 10),
      ...(today ? daily.achievements(dailyDone || [], today) : {}),   // Daily Starter, Thirty Days Running, A Hundred Dailies
    },
  };
}
// What to send: only values that went up since the last one sent. reported: {id: pct}, reportedScore: n.
function plan(values, reported, reportedScore) {
  const ach = Object.entries(values.achievements).filter(([id, p]) => p > (reported[id] || 0));
  return { achievements: ach.map(([id, p]) => ({ id, pct: p, banner: p >= 100 && (reported[id] || 0) < 100 })),
           score: values.leaderboard > (reportedScore || 0) ? values.leaderboard : null };
}
module.exports = { compute, plan };
