using Toybox.WatchUi as Ui;
using Toybox.Graphics as Gfx;
using Toybox.Lang as Lang;

// History screen — shows past daily sessions as a scrollable list.
// Shows 5 rows at a time; UP/DOWN scrolls; BACK returns to counter.
//
// Each row: "M/D" on the left, count in green on the right.
// Today's entry (index 0) is shown in white; older entries in light gray.
class HistoryView extends Ui.View {
    private var _sessions as Array;
    private var _offset as Number;

    private const ROW_HEIGHT = 26;
    private const VISIBLE_ROWS = 5;

    function initialize() {
        View.initialize();
        _sessions = [];
        _offset = 0;
    }

    function onLayout(dc as Gfx.Dc) {}

    function onShow() {
        _sessions = loadSessions();
        _offset = 0;
        Ui.requestUpdate();
    }

    // Called by HistoryDelegate to scroll the list.
    function scroll(delta as Number) {
        var maxOffset = _sessions.size() - VISIBLE_ROWS;
        if (maxOffset < 0) {
            maxOffset = 0;
        }
        _offset = _offset + delta;
        if (_offset < 0) {
            _offset = 0;
        }
        if (_offset > maxOffset) {
            _offset = maxOffset;
        }
        Ui.requestUpdate();
    }

    function onUpdate(dc as Gfx.Dc) {
        dc.setColor(Gfx.COLOR_BLACK, Gfx.COLOR_BLACK);
        dc.clear();

        // Title
        dc.setColor(Gfx.COLOR_WHITE, Gfx.COLOR_TRANSPARENT);
        dc.drawText(88, 14, Gfx.FONT_SMALL, "HISTORY",
            Gfx.TEXT_JUSTIFY_CENTER | Gfx.TEXT_JUSTIFY_VCENTER);

        // Separator
        dc.setColor(Gfx.COLOR_DK_GRAY, Gfx.COLOR_TRANSPARENT);
        dc.drawLine(20, 26, 156, 26);

        if (_sessions.size() == 0) {
            dc.setColor(Gfx.COLOR_DK_GRAY, Gfx.COLOR_TRANSPARENT);
            dc.drawText(88, 88, Gfx.FONT_SMALL, "No history yet",
                Gfx.TEXT_JUSTIFY_CENTER | Gfx.TEXT_JUSTIFY_VCENTER);
            return;
        }

        var end = _offset + VISIBLE_ROWS;
        if (end > _sessions.size()) {
            end = _sessions.size();
        }

        for (var i = _offset; i < end; i++) {
            var session = _sessions[i] as Dictionary;
            var dateStr = session["d"] as String;
            var countStr = (session["c"] as Number).toString();
            var y = 38 + (i - _offset) * ROW_HEIGHT;

            // Today's entry is brighter
            if (i == 0) {
                dc.setColor(Gfx.COLOR_WHITE, Gfx.COLOR_TRANSPARENT);
            } else {
                dc.setColor(Gfx.COLOR_LT_GRAY, Gfx.COLOR_TRANSPARENT);
            }
            dc.drawText(24, y, Gfx.FONT_TINY, dateStr,
                Gfx.TEXT_JUSTIFY_LEFT | Gfx.TEXT_JUSTIFY_VCENTER);

            dc.setColor(Gfx.COLOR_GREEN, Gfx.COLOR_TRANSPARENT);
            dc.drawText(152, y, Gfx.FONT_TINY, countStr,
                Gfx.TEXT_JUSTIFY_RIGHT | Gfx.TEXT_JUSTIFY_VCENTER);
        }

        // Scroll position indicator (shown only when list is longer than visible)
        if (_sessions.size() > VISIBLE_ROWS) {
            dc.setColor(Gfx.COLOR_DK_GRAY, Gfx.COLOR_TRANSPARENT);
            dc.drawText(88, 164, Gfx.FONT_XTINY,
                Lang.format("$1$-$2$ / $3$", [_offset + 1, end, _sessions.size()]),
                Gfx.TEXT_JUSTIFY_CENTER | Gfx.TEXT_JUSTIFY_VCENTER);
        }
    }

    function onHide() {}
}
