using Toybox.WatchUi as Ui;

// Button handler for the main counter screen.
//   START  → increment count
//   UP     → open history screen
//   BACK   → exit app (default system behaviour)
class CounterDelegate extends Ui.BehaviorDelegate {
    private var _view as CounterView;

    function initialize(view as CounterView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onKey(keyEvent as Ui.KeyEvent) as Boolean {
        var key = keyEvent.getKey();

        if (key == Ui.KEY_ENTER) {
            _view.increment();
            Ui.requestUpdate();
            return true;
        }

        if (key == Ui.KEY_UP) {
            var histView = new HistoryView();
            var histDelegate = new HistoryDelegate(histView);
            Ui.pushView(histView, histDelegate, Ui.SLIDE_UP);
            return true;
        }

        return false;
    }
}
