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
    function onSample(timeMs as Number, timerSec as Number, speed as Float?, altitude as Float?, distance as Float?) as Boolean {
        return false;
    }

    //! 記録中に下のボタンが押された。ラップを区切るときは true を返す
    function onLapButton(timerSec as Number, distance as Float?) as Boolean {
        return false;
    }

    //! 一時停止した
    function onPause() as Void {
    }

    //! 保存の直前（FIT フィールドの確定のみ。保存が失敗しても状態を壊さない）
    function onBeforeSave(timerSec as Number, distance as Float?) as Void {
    }

    //! 保存に成功した直後
    function onSaved(timerSec as Number, distance as Float?) as Void {
    }

    //! 記録を破棄した
    function onDiscard() as Void {
    }

    //! 「記録中」の代わりに出す状態。なければ null
    function getStatus() as ResourceId? {
        return null;
    }

    //! 詳細画面の名前。詳細画面がなければ null
    function getDetailLabel() as ResourceId? {
        return null;
    }

    function openDetail() as Void {
    }

    //! 画面の下に出す 4 項目（左上・右上・左下・右下）
    function getMetrics(info as Activity.Info?) as Array<Metric> {
        return [] as Array<Metric>;
    }
}
