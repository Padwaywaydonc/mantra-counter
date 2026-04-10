using Toybox.WatchUi as Ui;
using Toybox.Graphics as Gfx;
using Toybox.Lang as Lang;

// History screen — monochrome minimal, 208×208.
// 5 rows visible, scrollable. Today in white, older in dark gray.
class HistoryView extends Ui.View {
    private var _sessions;
    private var _offset;

    private const ROW_HEIGHT = 26;
    private const VISIBLE_ROWS = 5;

    function initialize() {
        View.initialize();
        _sessions = [];
        _offset = 0;
    }

    function onLayout(dc) {}

    function onShow() {
        _sessions = loadSessions();
        _offset = 0;
        Ui.requestUpdate();
    }

    function scroll(delta) {
        var maxOffset = _sessions.size() - VISIBLE_ROWS;
        if (maxOffset < 0) { maxOffset = 0; }
        _offset = _offset + delta;
        if (_offset < 0) { _offset = 0; }
        if (_offset > maxOffset) { _offset = maxOffset; }
        Ui.requestUpdate();
    }

    function onUpdate(dc) {
        dc.setColor(Gfx.COLOR_BLACK, Gfx.COLOR_BLACK);
        dc.clear();

        // Title
        dc.setColor(Gfx.COLOR_LT_GRAY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(104, 16, Gfx.FONT_SMALL, "HISTORY",
            Gfx.TEXT_JUSTIFY_CENTER | Gfx.TEXT_JUSTIFY_VCENTER);

        // Separator
        dc.setColor(Gfx.COLOR_DK_GRAY, Gfx.COLOR_TRANSPARENT);
        dc.drawLine(24, 30, 184, 30);

        if (_sessions.size() == 0) {
            dc.setColor(Gfx.COLOR_DK_GRAY, Gfx.COLOR_TRANSPARENT);
            dc.drawText(104, 104, Gfx.FONT_SMALL, "no history yet",
                Gfx.TEXT_JUSTIFY_CENTER | Gfx.TEXT_JUSTIFY_VCENTER);
            return;
        }

        var end = _offset + VISIBLE_ROWS;
        if (end > _sessions.size()) { end = _sessions.size(); }

        for (var i = _offset; i < end; i++) {
            var session = _sessions[i];
            var dateStr = session["d"];
            var countStr = session["c"].toString();
            var y = 44 + (i - _offset) * ROW_HEIGHT;

            // Today in white, older entries in dark gray
            if (i == 0) {
                dc.setColor(Gfx.COLOR_WHITE, Gfx.COLOR_TRANSPARENT);
            } else {
                dc.setColor(Gfx.COLOR_DK_GRAY, Gfx.COLOR_TRANSPARENT);
            }
            dc.drawText(28, y, Gfx.FONT_TINY, dateStr,
                Gfx.TEXT_JUSTIFY_LEFT | Gfx.TEXT_JUSTIFY_VCENTER);
            dc.drawText(180, y, Gfx.FONT_TINY, countStr,
                Gfx.TEXT_JUSTIFY_RIGHT | Gfx.TEXT_JUSTIFY_VCENTER);
        }

        // Scroll indicator
        if (_sessions.size() > VISIBLE_ROWS) {
            dc.setColor(Gfx.COLOR_DK_GRAY, Gfx.COLOR_TRANSPARENT);
            dc.drawText(104, 190, Gfx.FONT_XTINY,
                Lang.format("$1$/$2$", [_offset + 1, _sessions.size()]),
                Gfx.TEXT_JUSTIFY_CENTER | Gfx.TEXT_JUSTIFY_VCENTER);
        }
    }

    function onHide() {}
}
