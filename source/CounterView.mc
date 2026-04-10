using Toybox.WatchUi as Ui;
using Toybox.Graphics as Gfx;

// Main counting screen.
// Layout (176×176 round display):
//   y=28  — "MANTRA" label (small, gray)
//   y=88  — count in big digits (white, centered)
//   y=158 — hint text (tiny, dark gray)
class CounterView extends Ui.View {
    private var _count as Number;

    function initialize() {
        View.initialize();
        _count = 0;
    }

    function onLayout(dc as Gfx.Dc) {}

    // Called every time this view becomes visible — reload today's count.
    function onShow() {
        _count = loadTodayCount();
        Ui.requestUpdate();
    }

    function onUpdate(dc as Gfx.Dc) {
        // Black background
        dc.setColor(Gfx.COLOR_BLACK, Gfx.COLOR_BLACK);
        dc.clear();

        // "MANTRA" title
        dc.setColor(Gfx.COLOR_LT_GRAY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(88, 28, Gfx.FONT_SMALL, "MANTRA",
            Gfx.TEXT_JUSTIFY_CENTER | Gfx.TEXT_JUSTIFY_VCENTER);

        // Count — large number
        dc.setColor(Gfx.COLOR_WHITE, Gfx.COLOR_TRANSPARENT);
        dc.drawText(88, 90, Gfx.FONT_NUMBER_HOT, _count.toString(),
            Gfx.TEXT_JUSTIFY_CENTER | Gfx.TEXT_JUSTIFY_VCENTER);

        // Navigation hint
        dc.setColor(Gfx.COLOR_DK_GRAY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(88, 158, Gfx.FONT_XTINY, "UP: history",
            Gfx.TEXT_JUSTIFY_CENTER | Gfx.TEXT_JUSTIFY_VCENTER);
    }

    function onHide() {}

    // Increment today's count and persist it immediately.
    function increment() {
        _count = _count + 1;
        saveTodayCount(_count);
    }
}
