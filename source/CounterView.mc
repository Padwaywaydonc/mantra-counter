using Toybox.WatchUi as Ui;
using Toybox.Graphics as Gfx;

// Main counting screen — pure number, 208×208 round screen.
// Center: (104, 104)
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
        dc.setColor(Gfx.COLOR_BLACK, Gfx.COLOR_BLACK);
        dc.clear();

        // Large white count, centered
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
