using Toybox.Application as App;
using Toybox.WatchUi as Ui;
using Toybox.Time as Time;
using Toybox.Time.Gregorian as Calendar;
using Toybox.Lang as Lang;

// ── Entry point ──────────────────────────────────────────────────────────────

class MantraCounterApp extends App.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        var view = new CounterView();
        var delegate = new CounterDelegate(view);
        return [view, delegate];
    }
}

// ── Storage helpers (shared by both views) ───────────────────────────────────

// Returns today's date as a short string e.g. "4/10"
function getTodayKey() {
    var info = Calendar.info(Time.now(), Time.FORMAT_SHORT);
    return Lang.format("$1$/$2$", [info.month, info.day]);
}

// Returns the persisted sessions array, or an empty array if none saved yet.
// Each element is a Dictionary: { "d" => String, "c" => Number }
function loadSessions() {
    var data = App.Storage.getValue("sessions");
    if (data == null) {
        return [];
    }
    return data as Array;
}

// Returns the mantra count for today (0 if today has no entry yet).
function loadTodayCount() {
    var sessions = loadSessions();
    var today = getTodayKey();
    if (sessions.size() > 0) {
        var first = sessions[0] as Dictionary;
        if ((first["d"] as String).equals(today)) {
            return first["c"] as Number;
        }
    }
    return 0;
}

// Persists the count for today. Creates a new session entry if today is new;
// updates the existing one if today is already the most recent session.
// Keeps at most 30 sessions.
function saveTodayCount(count as Number) {
    var sessions = loadSessions();
    var today = getTodayKey();
    var entry = {"d" => today, "c" => count};

    if (sessions.size() > 0 && (sessions[0] as Dictionary)["d"].equals(today)) {
        // Update today's existing entry
        sessions[0] = entry;
    } else {
        // Prepend a new entry for today
        var updated = [entry] as Array;
        updated.addAll(sessions);
        sessions = updated;
    }

    if (sessions.size() > 30) {
        sessions = sessions.slice(0, 30);
    }

    App.Storage.setValue("sessions", sessions);
}
