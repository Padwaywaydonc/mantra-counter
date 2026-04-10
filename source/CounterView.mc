using Toybox.WatchUi as Ui;
using Toybox.Graphics as Gfx;

// Main counting screen — ensō style.
// Screen: 208×208 round, center: (104, 104)
//
// Layout:
//   Ensō ring  — thick white arc (radii 80–92), gap at top-right (~40°)
//   Count      — FONT_NUMBER_HOT, white, centered in circle
//   Hint       — FONT_XTINY, dark gray, bottom
class CounterView extends Ui.View {
    private var _count;

    function initialize() {
        View.initialize();
        _count = 0;
    }

    function onLayout(dc) {}

    function onShow() {
        _count = loadTodayCount();
        Ui.requestUpdate();
    }

    function onUpdate(dc) {
        // Black background
        dc.setColor(Gfx.COLOR_BLACK, Gfx.COLOR_BLACK);
        dc.clear();

        // Ensō — thick incomplete circle, gap at top-right (~40°)
        // Garmin angles: 0=east, 90=north. Gap between 70° and 110°.
        // ARC_COUNTER_CLOCKWISE from 110° → 70° = 320° of arc.
        dc.setColor(Gfx.COLOR_WHITE, Gfx.COLOR_TRANSPARENT);
        for (var r = 80; r <= 92; r++) {
            dc.drawArc(104, 104, r, Gfx.ARC_COUNTER_CLOCKWISE, 110, 70);
        }

        // Count — large, white, centered
        dc.setColor(Gfx.COLOR_WHITE, Gfx.COLOR_TRANSPARENT);
        dc.drawText(104, 104, Gfx.FONT_NUMBER_HOT, _count.toString(),
            Gfx.TEXT_JUSTIFY_CENTER | Gfx.TEXT_JUSTIFY_VCENTER);

        // Subtle nav hint
        dc.setColor(Gfx.COLOR_DK_GRAY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(104, 185, Gfx.FONT_XTINY, "UP: history",
            Gfx.TEXT_JUSTIFY_CENTER | Gfx.TEXT_JUSTIFY_VCENTER);
    }

    function onHide() {}

    function increment() {
        _count = _count + 1;
        saveTodayCount(_count);
    }
}
