import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class StillcueApp extends Application.AppBase {
    function initialize() { AppBase.initialize(); }
    function getInitialView() as [Views] or [Views, InputDelegates] {
        var view = new StillcueView();
        return [view,new ShutterInput(view)];
    }
}

class ShutterInput extends WatchUi.BehaviorDelegate {
    private var view as StillcueView;
    function initialize(screen as StillcueView) {
        BehaviorDelegate.initialize();
        view = screen;
    }

    function onTap(evt as ClickEvent) as Boolean {
        var p = evt.getCoordinates();
        view.tap((p[0]/view.scale).toNumber(),(p[1]/view.scale).toNumber());
        return true;
    }

    (:dragAPI)
    function onDrag(evt as DragEvent) as Boolean {
        return view.drag(evt.getType(),(evt.getCoordinates()[0]/view.scale).toNumber());
    }

    function onSwipe(evt as SwipeEvent) as Boolean {
        return view.swipe(evt.getDirection());
    }

    function onKey(evt as KeyEvent) as Boolean {
        var key = evt.getKey();
        if (key == WatchUi.KEY_UP) { return view.stepControl(-1); }
        if (key == WatchUi.KEY_DOWN) { return view.stepControl(1); }
        if (key == WatchUi.KEY_ENTER) { view.pressControl(); return true; }
        return false;
    }

    function onBack() as Boolean { return view.back(); }
}
