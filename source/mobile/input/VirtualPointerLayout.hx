package mobile.input;

#if (mobile && FLX_MOUSE)
import flixel.util.FlxSave;

typedef VirtualPointerLayoutItem = {
    var id:String;
    var action:String;
    var x:Float;
    var y:Float;
    var width:Float;
    var height:Float;
    var alpha:Float;
    var visible:Bool;
}

class VirtualPointerLayout {
    public var controls:Array<VirtualPointerLayoutItem>;
    public var sensitivity:Float = 0.5;
    public static function defaultControls():Array<VirtualPointerLayoutItem> return [
        {id: "left", action: "left", x: 0.025, y: 0.77, width: 0.10, height: 0.08, alpha: 1, visible: true},
        {id: "right", action: "right", x: 0.135, y: 0.77, width: 0.10, height: 0.08, alpha: 1, visible: true},
        {id: "wheel", action: "wheel", x: 0.87, y: 0.38, width: 0.10, height: 0.16, alpha: 1, visible: true}
    ];
    public static function load():VirtualPointerLayout return new VirtualPointerLayout();
    final saveData:FlxSave;
    final bound:Bool;
    public static inline final MAX_CONTROLS:Int = 24;

    function new() {
        controls = defaultControls();
        saveData = new FlxSave();
        bound = saveData.bind('virtualPointerLayout', 'NovaFlare');
        if (bound) {
            var savedSensitivity:Dynamic = saveData.data.sensitivity;
            if (number(savedSensitivity)) sensitivity = clamp(savedSensitivity, 0, 1);
            var saved:Dynamic = saveData.data.controls;
            if (Std.isOfType(saved, Array)) {
                var valid:Array<VirtualPointerLayoutItem> = [];
                for (item in (cast saved:Array<Dynamic>)) {
                    if (valid.length >= MAX_CONTROLS) break;
                    if (item != null && Std.isOfType(item.id, String) && Std.isOfType(item.action, String)
                        && number(item.x) && number(item.y) && number(item.width) && number(item.height) && number(item.alpha)
                        && Std.isOfType(item.visible, Bool)) {
                        var width = clamp(item.width, 0.02, 1);
                        var height = clamp(item.height, 0.02, 1);
                        valid.push({id: item.id, action: item.action, x: clamp(item.x, 0, 1 - width), y: clamp(item.y, 0, 1 - height),
                            width: width, height: height,
                            alpha: clamp(item.alpha, 0.1, 1), visible: item.visible});
                    }
                }
                if (valid.length > 0 || (cast saved:Array<Dynamic>).length == 0) controls = valid;
            }
        }
    }
    public function save():Bool return saveControls(controls);
    public function saveControls(items:Array<VirtualPointerLayoutItem>):Bool {
        if (!bound || items.length > MAX_CONTROLS) return false;
        var previous = saveData.data.controls;
        var previousSensitivity = saveData.data.sensitivity;
        saveData.data.controls = copyItems(items);
        saveData.data.sensitivity = sensitivity;
        if (!saveData.flush()) {
            saveData.data.controls = previous;
            saveData.data.sensitivity = previousSensitivity;
            return false;
        }
        controls = copyItems(items);
        return true;
    }
    public static function copyItems(items:Array<VirtualPointerLayoutItem>):Array<VirtualPointerLayoutItem> {
        return [for (item in items) {id: item.id, action: item.action, x: item.x, y: item.y,
            width: item.width, height: item.height, alpha: item.alpha, visible: item.visible}];
    }
    static function number(value:Dynamic):Bool return (Std.isOfType(value, Int) || Std.isOfType(value, Float)) && Math.isFinite(value);
    static function clamp(value:Float, min:Float, max:Float):Float return Math.max(min, Math.min(max, value));
}
#end
