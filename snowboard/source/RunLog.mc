import Toybox.Application;
import Toybox.Lang;

//! 滑走 1 本分の記録
class RunRecord {
    var start as Number; // UNIX 秒
    var duration as Number; // 秒
    var distance as Float; // m
    var descent as Float; // m
    var topSpeed as Float; // m/s

    function initialize(start as Number, duration as Number, distance as Float, descent as Float, topSpeed as Float) {
        self.start = start;
        self.duration = duration;
        self.distance = distance;
        self.descent = descent;
        self.topSpeed = topSpeed;
    }
}

//! 滑走の記録を時計に保存する。アプリを閉じても残り、古いものから LIMIT 本を超えた分を消す
module RunLog {
    const KEY = "runs";
    const LIMIT = 100;

    function load() as Array<RunRecord> {
        var stored = Application.Storage.getValue(KEY) as Array<Array<Number or Float> >?;
        var runs = [] as Array<RunRecord>;
        if (stored != null) {
            for (var i = 0; i < stored.size(); i++) {
                var row = stored[i];
                runs.add(new RunRecord(row[0].toNumber(), row[1].toNumber(), row[2].toFloat(), row[3].toFloat(), row[4].toFloat()));
            }
        }
        return runs;
    }

    function add(run as RunRecord) as Void {
        var runs = load();
        runs.add(run);
        store(runs.slice(-LIMIT, null));
    }

    //! 開始時刻が from 以降の滑走
    function since(from as Number) as Array<RunRecord> {
        var runs = load();
        var result = [] as Array<RunRecord>;
        for (var i = 0; i < runs.size(); i++) {
            if (runs[i].start >= from) {
                result.add(runs[i]);
            }
        }
        return result;
    }

    function remove(start as Number) as Void {
        var runs = load();
        var kept = [] as Array<RunRecord>;
        for (var i = 0; i < runs.size(); i++) {
            if (runs[i].start != start) {
                kept.add(runs[i]);
            }
        }
        store(kept);
    }

    function removeSince(from as Number) as Void {
        var runs = load();
        var kept = [] as Array<RunRecord>;
        for (var i = 0; i < runs.size(); i++) {
            if (runs[i].start < from) {
                kept.add(runs[i]);
            }
        }
        store(kept);
    }

    function store(runs as Array<RunRecord>) as Void {
        var rows = [] as Array<Application.PropertyValueType>;
        for (var i = 0; i < runs.size(); i++) {
            var run = runs[i];
            rows.add([run.start, run.duration, run.distance, run.descent, run.topSpeed] as Array<Application.PropertyValueType>);
        }
        Application.Storage.setValue(KEY, rows as Array<Application.PropertyValueType>);
    }
}
