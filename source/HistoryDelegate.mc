using Toybox.WatchUi as Ui;

// Button handler for the history screen.
//   DOWN   → scroll list down (older sessions)
//   UP     → scroll list up (newer sessions)
//   BACK   → return to counter screen
class HistoryDelegate extends Ui.BehaviorDelegate {
    private var _view as HistoryView;

    function initialize(view as HistoryView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onKey(keyEvent as Ui.KeyEvent) as Boolean {
        var key = keyEvent.getKey();

        if (key == Ui.KEY_DOWN) {
            _view.scroll(1);
            return true;
        }

        if (key == Ui.KEY_UP) {
            _view.scroll(-1);
            return true;
        }

        return false;
    }

    // BACK button — pop history and slide back down to the counter.
    function onBack() as Boolean {
        Ui.popView(Ui.SLIDE_DOWN);
        return true;
    }
}
