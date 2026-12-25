import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

//! 滑走の一覧（新しい順）。選ぶと削除できる
module RunList {
    function open(tracker as SnowboardTracker) as Void {
        var runs = RunLog.load();
        var menu = new WatchUi.Menu2({:title => Rez.Strings.RunList});
        var items = [] as Array<WatchUi.MenuItem>;
        var number = 0;
        var day = -1;
        for (var i = 0; i < runs.size(); i++) {
            var run = runs[i];
            var date = Gregorian.info(new Time.Moment(run.start), Time.FORMAT_SHORT);
            var runDay = date.year * 10000 + (date.month as Number) * 100 + date.day;
            number = runDay == day ? number + 1 : 1; // 本数は日ごとに数え直す
            day = runDay;
            var label = "#" + number + "  " + run.descent.format("%.0f") + " m  " + Format.km(run.distance);
            var detail = date.month + "/" + date.day + " " + date.hour + ":" + date.min.format("%02d")
                + "  " + Format.duration(run.duration * 1000)
                + "  " + Format.kmh(run.topSpeed) + " km/h";
            items.add(new WatchUi.MenuItem(label, detail, run.start, null));
        }
        for (var i = items.size() - 1; i >= 0; i--) {
            menu.addItem(items[i]);
        }
        if (items.size() == 0) {
            menu.addItem(new WatchUi.MenuItem(Rez.Strings.NoRuns, null, null, null));
        }
        WatchUi.pushView(menu, new RunListDelegate(menu, tracker), WatchUi.SLIDE_UP);
    }
}

class RunListDelegate extends WatchUi.Menu2InputDelegate {
    private var _menu as WatchUi.Menu2;
    private var _tracker as SnowboardTracker;

    function initialize(menu as WatchUi.Menu2, tracker as SnowboardTracker) {
        Menu2InputDelegate.initialize();
        _menu = menu;
        _tracker = tracker;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id instanceof Number) {
            var message = WatchUi.loadResource(Rez.Strings.DeleteRun) as String;
            WatchUi.pushView(new WatchUi.Confirmation(message), new DeleteRunDelegate(_menu, _tracker, id), WatchUi.SLIDE_UP);
        }
    }
}

class DeleteRunDelegate extends WatchUi.ConfirmationDelegate {
    private var _menu as WatchUi.Menu2;
    private var _tracker as SnowboardTracker;
    private var _start as Number;

    function initialize(menu as WatchUi.Menu2, tracker as SnowboardTracker, start as Number) {
        ConfirmationDelegate.initialize();
        _menu = menu;
        _tracker = tracker;
        _start = start;
    }

    function onResponse(response as WatchUi.Confirm) as Boolean {
        if (response == WatchUi.CONFIRM_YES) {
            RunLog.remove(_start);
            _tracker.refresh();
            var index = _menu.findItemById(_start);
            if (index >= 0) {
                _menu.deleteItem(index);
            }
            if (RunLog.load().size() == 0) {
                _menu.addItem(new WatchUi.MenuItem(Rez.Strings.NoRuns, null, null, null));
            }
        }
        return true;
    }
}
