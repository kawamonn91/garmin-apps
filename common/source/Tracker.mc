import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Lang;

//! 画面の下に並べる項目（見出しと値）
typedef Metric as [Lang.ResourceId, Lang.String];

//! 競技ごとの違いをまとめる土台。アプリ側で継承する。
class Tracker {
    function initialize() {
    }

    function getSport() as Activity.Sport {
        return Activity.SPORT_GENERIC;
    }

    //! Garmin Connect に残る名前
    function getName() as String {
        return "Activity";
    }

    //! FIT ファイルに独自の項目を足す
    function createFields(session as ActivityRecording.Session) as Void {
    }

    //! 測位のたびに呼ばれる。ラップを区切るときは true を返す
    function onSample(timeMs as Number, speed as Float?, altitude as Float?) as Boolean {
        return false;
    }

    //! 画面の下に出す 4 項目（左上・右上・左下・右下）
    function getMetrics(info as Activity.Info?) as Array<Metric> {
        return [] as Array<Metric>;
    }
}
