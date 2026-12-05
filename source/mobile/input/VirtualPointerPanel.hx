package mobile.input;

#if (mobile && FLX_MOUSE)
import haxe.ds.StringMap;
import mobile.input.VirtualPointerLayout.VirtualPointerLayoutItem;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.geom.Rectangle;
import openfl.text.TextField;
import openfl.text.TextFormat;
import openfl.text.TextFormatAlign;

/** Draws the overlay and maps touch coordinates independently of input dispatch. */
class VirtualPointerPanel extends Sprite
{
    static inline final REFERENCE_SHORT_EDGE = 720;
    static inline final TEXT = 0x202020;
    static inline final SUBTLE_TEXT = 0x383838;

    var controls:Array<PointerPanelControl> = [];
    var controlsByAction:StringMap<Array<PointerPanelControl>> = new StringMap();
    var bounds:Rectangle = new Rectangle();
    var slider:Shape;
    var sliderTrack:Rectangle;
    var sensitivity:Float = 0.5;

    public function new()
    {
        super();
        mouseEnabled = false;
        mouseChildren = false;
    }

    public function layout(stageWidth:Float, stageHeight:Float, keyboardVisible:Bool, settings:VirtualPointerLayout):Void
    {
        removeChildren();
        graphics.clear();
        controls = [];
        controlsByAction = new StringMap();
        slider = null;
        sliderTrack = null;
        sensitivity = clamp(settings.sensitivity, 0, 1);

        final metrics = measure(stageWidth, stageHeight, keyboardVisible);
        scaleX = scaleY = metrics.scale;
        final panel = metrics.panel;
        bounds.copyFrom(panel);
        final viewport = new Rectangle(0, 0, stageWidth, stageHeight);
        final toolbarStage = scaleRect(panel, metrics.scale);

        for (item in settings.controls)
        {
            final name = actionLabel(item.action);
            if (!item.visible || name == null) continue;
            final area = scaleRect(controlBounds(item, viewport, toolbarStage), 1 / metrics.scale);
            addButton(item.action, name, area, {size: Math.min(18, area.height * 0.43), alpha: item.alpha});
        }

        final toolbar = new Shape();
        toolbar.graphics.beginFill(0x383838, 0.84);
        toolbar.graphics.drawRoundRect(panel.x, panel.y, panel.width, panel.height, 12);
        toolbar.graphics.endFill();
        addChild(toolbar);
        final row = new Rectangle(panel.x + metrics.padding, panel.y + metrics.padding, metrics.innerWidth, metrics.rowHeight);
        drawToolbar(row, metrics.gap, keyboardVisible, metrics.oneRow);
        if (keyboardVisible)
            drawKeyboard(new Rectangle(row.x, row.y + metrics.rowsHeight + metrics.gap, metrics.innerWidth, metrics.keyboardHeight), metrics.gap);
    }

    static function measure(stageWidth:Float, stageHeight:Float, keyboardVisible:Bool):PointerPanelMetrics
    {
        final displayScale = Math.max(1, Math.min(stageWidth, stageHeight) / REFERENCE_SHORT_EDGE);
        final viewportWidth = stageWidth / displayScale;
        final viewportHeight = stageHeight / displayScale;
        final margin = clamp(Math.min(viewportWidth, viewportHeight) * 0.025, 5, 18);
        final padding = clamp(viewportWidth * 0.013, 5, 8);
        final panelWidth = Math.max(1, Math.min(viewportWidth - margin * 2, keyboardVisible ? 1056 : 760));
        final innerWidth = Math.max(1, panelWidth - padding * 2);
        final oneRow = innerWidth >= 580;
        final rowHeight = clamp(viewportHeight * 0.064, 30, 40);
        final gap = Math.max(4, padding * 0.75);
        final keyboardHeight = keyboardVisible ? clamp(viewportHeight * 0.325, 76, 239) : 0;
        final rowsHeight = rowHeight * (oneRow ? 1 : 2) + (oneRow ? 0 : gap);
        final panelHeight = padding * 2 + rowsHeight + (keyboardVisible ? gap + keyboardHeight : 0);
        final panelX = (viewportWidth - panelWidth) * 0.5;
        final panelY = Math.max(0, viewportHeight - panelHeight - margin);
        return {
            scale: displayScale, panel: new Rectangle(panelX, panelY, panelWidth, panelHeight), padding: padding,
            innerWidth: innerWidth, oneRow: oneRow, rowHeight: rowHeight, gap: gap, rowsHeight: rowsHeight, keyboardHeight: keyboardHeight
        };
    }

    public static function toolbarBounds(stageWidth:Float, stageHeight:Float, keyboardVisible:Bool = false):Rectangle
    {
        final metrics = measure(stageWidth, stageHeight, keyboardVisible);
        return scaleRect(metrics.panel, metrics.scale);
    }

    public static function controlBounds(item:VirtualPointerLayoutItem, viewport:Rectangle, toolbar:Rectangle, ?area:Rectangle):Rectangle
    {
        if (area == null) area = new Rectangle();
        area.setTo(viewport.x + item.x * viewport.width, viewport.y + item.y * viewport.height,
            item.width * viewport.width, item.height * viewport.height);
        if (area.intersects(toolbar))
        {
            final gap = Math.max(2, Math.min(viewport.width, viewport.height) * 0.008);
            area.y = Math.max(viewport.y, toolbar.y - area.height - gap);
        }
        return area;
    }

    static function scaleRect(rect:Rectangle, scale:Float):Rectangle
        return new Rectangle(rect.x * scale, rect.y * scale, rect.width * scale, rect.height * scale);

    public static function actionLabel(action:String):Null<String>
    {
        return switch (action)
        {
            case "left": "LMB";
            case "right": "RMB";
            case "wheel": "Wheel";
            case "back": "Back";
            case "copy": "Copy";
            case "paste": "Paste";
            case "key:up": "Up";
            case "key:down": "Down";
            case "key:left": "Left";
            case "key:right": "Right";
            default: VirtualPointerKeyboard.find(action)?.label;
        }
    }

    public function actionAt(stageX:Float, stageY:Float):Null<String>
    {
        final localX = toLocalX(stageX);
        final localY = (stageY - y) / scaleY;
        var index = controls.length;
        while (index-- > 0)
            if (controls[index].bounds.contains(localX, localY)) return controls[index].action;
        return bounds.contains(localX, localY) ? "idle" : null;
    }

    public function sensitivityAt(stageX:Float):Float
    {
        if (sliderTrack == null) return sensitivity;
        return clamp((toLocalX(stageX) - sliderTrack.x) / sliderTrack.width, 0, 1);
    }

    inline function toLocalX(stageX:Float):Float
        return (stageX - x) / scaleX;

    public function setSensitivity(value:Float):Void
    {
        sensitivity = clamp(value, 0, 1);
        if (slider != null) drawSlider();
    }

    public function setPressed(action:String, active:Bool):Void
    {
        final group = controlsByAction.get(action);
        if (group == null) return;
        for (control in group)
        {
            if (control.pressed == active) continue;
            control.pressed = active;
            drawButtonSkin(control);
        }
    }

    function drawToolbar(area:Rectangle, gap:Float, keyboardVisible:Bool, oneRow:Bool):Void
    {
        final buttons = [
            {action: "back", label: "Back"},
            {action: "copy", label: "Copy"},
            {action: "paste", label: "Paste"},
            {action: "layout", label: "Layout"},
            {action: "keyboard", label: keyboardVisible ? "Hide keys" : "Keyboard"},
            {action: "close", label: "Close"}
        ];
        if (keyboardVisible) buttons.insert(buttons.length - 1, {action: "ime", label: "IME"});
        final sliderWidth = Math.min(164, oneRow ? area.width * 0.26 : area.width);
        final buttonSpace = oneRow ? area.width - sliderWidth - gap : area.width;
        final width = Math.max(1, (buttonSpace - gap * (buttons.length - 1)) / buttons.length);
        final size = Math.min(16, area.height * 0.43);
        for (index => button in buttons)
            addButton(button.action, button.label, new Rectangle(area.x + index * (width + gap), area.y, width, area.height), {size: size});
        buildSlider(new Rectangle(area.right - sliderWidth, oneRow ? area.y : area.bottom + gap,
            sliderWidth, area.height));
        setPressed("keyboard", keyboardVisible);
    }

    function buildSlider(area:Rectangle):Void
    {
        final control = addControl("sensitivity", area);
        drawButtonSkin(control);
        final font = Math.min(14, area.height * 0.38);
        final titleWidth = Math.min(66, area.width * 0.52);
        addLabel(control.view, "Sensitivity", new Rectangle(0, 0, titleWidth, area.height), {size: font, color: SUBTLE_TEXT});
        sliderTrack = new Rectangle(area.x + titleWidth + 1, area.y + area.height * 0.5 - 2,
            Math.max(1, area.width - titleWidth - 12), 4);
        slider = new Shape();
        addChild(slider);
        drawSlider();
    }

    function drawSlider():Void
    {
        final track = sliderTrack;
        final ink = slider.graphics;
        ink.clear();
        ink.beginFill(0x777777, 0.72);
        ink.drawRoundRect(track.x, track.y, track.width, track.height, track.height);
        ink.endFill();

        final knobX = track.x + track.width * sensitivity;
        final knobY = track.y + track.height * 0.5;
        ink.beginFill(0x454545);
        ink.drawCircle(knobX, knobY, 5.5);
        ink.endFill();
    }

    function drawKeyboard(area:Rectangle, gap:Float):Void
    {
        final spacing = Math.max(2, gap * 0.57);
        final rowPadding = spacing + 2;
        final rowHeight = (area.height - rowPadding * 2 - spacing * (VirtualPointerKeyboard.rows.length - 1)) / VirtualPointerKeyboard.rows.length;
        if (rowHeight <= 1) return;
        var rowY = area.y + rowPadding;
        for (row in VirtualPointerKeyboard.rows)
        {
            var units:Float = 0;
            for (key in row) units += key.weight;
            final unitWidth = (area.width - rowPadding * 2 - spacing * (row.length - 1)) / units;
            var keyX = area.x + rowPadding;
            for (key in row)
            {
                final keyWidth = key.weight * unitWidth;
                final size = Math.min(17, Math.min(rowHeight * 0.55, keyWidth / Math.max(1.4, key.label.length * 0.64)));
                addButton(key.action, actionLabel(key.action) ?? key.label, new Rectangle(keyX, rowY, keyWidth, rowHeight), {size: size});
                keyX += keyWidth + spacing;
            }
            rowY += rowHeight + spacing;
        }
    }

    function addButton(action:String, label:String, area:Rectangle, style:PointerLabelStyle):Void
    {
        final control = addControl(action, area, style.alpha ?? 1);
        drawButtonSkin(control);
        addLabel(control.view, label, new Rectangle(0, 0, area.width, area.height), style);
    }

    function addControl(action:String, area:Rectangle, opacity:Float = 1):PointerPanelControl
    {
        final view = new Sprite();
        view.mouseEnabled = false;
        view.mouseChildren = false;
        view.x = area.x;
        view.y = area.y;
        view.alpha = opacity;
        addChild(view);
        final control = {action: action, bounds: area, view: view, pressed: false};
        controls.push(control);
        final group = controlsByAction.get(action);
        if (group == null) controlsByAction.set(action, [control]);
        else group.push(control);
        return control;
    }

    function drawButtonSkin(control:PointerPanelControl):Void
    {
        final area = control.bounds;
        final ink = control.view.graphics;
        ink.clear();
        ink.beginFill(control.pressed ? 0xB0B0B0 : 0xE8E8E8, control.pressed ? 0.75 : 0.64);
        ink.drawRoundRect(0, 0, area.width, area.height, 8);
        ink.endFill();
    }

    function addLabel(target:Sprite, label:String, area:Rectangle, style:PointerLabelStyle):Void
    {
        final text = new TextField();
        final fontSize = Std.int(Math.max(5, style.size));
        final format = new TextFormat("_sans", fontSize, style.color ?? TEXT, false, null, null, null, null,
            TextFormatAlign.CENTER);
        text.defaultTextFormat = format;
        text.selectable = false;
        text.mouseEnabled = false;
        text.width = Math.max(1, area.width);
        text.height = Math.max(1, area.height);
        text.x = area.x;
        text.text = label;
        final availableWidth = text.width - 5;
        if (availableWidth > 0 && text.textWidth > availableWidth)
        {
            format.size = Std.int(Math.max(5, fontSize * availableWidth / text.textWidth));
            text.setTextFormat(format);
        }
        text.y = area.y + Math.max(0, (area.height - text.textHeight) * 0.5 - 2);
        target.addChild(text);
    }

    static inline function clamp(value:Float, min:Float, max:Float):Float
        return Math.max(min, Math.min(max, value));
}

private typedef PointerPanelMetrics =
{
    final scale:Float;
    final panel:Rectangle;
    final padding:Float;
    final innerWidth:Float;
    final oneRow:Bool;
    final rowHeight:Float;
    final gap:Float;
    final rowsHeight:Float;
    final keyboardHeight:Float;
}

private typedef PointerPanelControl =
{
    var action:String;
    var bounds:Rectangle;
    var view:Sprite;
    var pressed:Bool;
}

private typedef PointerLabelStyle =
{
    final size:Float;
    @:optional final color:Int;
    @:optional final alpha:Float;
}
#end
