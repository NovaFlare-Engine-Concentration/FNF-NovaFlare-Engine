package mobile.input;

#if (mobile && FLX_MOUSE)
import mobile.input.VirtualPointerLayout.VirtualPointerLayoutItem;
import openfl.display.Sprite;
import openfl.geom.Rectangle;
import haxe.ds.ObjectMap;
import openfl.text.TextField;
import openfl.text.TextFormat;

/** A stage-sized editor. The overlay forwards touch events to handleTouch. */
typedef VirtualPointerAction = { var action:String; var label:String; }

class VirtualPointerLayoutEditor extends Sprite {
    final model:VirtualPointerLayout;
    final actions:Array<VirtualPointerAction>;
    final onClose:Void->Void;
    var draft:Array<VirtualPointerLayoutItem>;
    var itemViews:ObjectMap<VirtualPointerLayoutItem, Sprite> = new ObjectMap();
    var status:String = "Drag a control to move it";
    var selected:VirtualPointerLayoutItem;
    var actionIndex:Int = 0;
    var dockBottom:Bool = false;
    var choosingKey:Bool = false;
    var keyPage:Int = 0;
    static inline final KEYS_PER_PAGE = 16;
    var activeTouch:Int = -1;
    var pressedTool:Int = -1;
    var offsetX:Float = 0;
    var offsetY:Float = 0;
    var lastDragX:Float = 0;
    var lastDragY:Float = 0;
    var surfaceWidth:Float;
    var surfaceHeight:Float;
    final viewport = new Rectangle();
    final itemBounds = new Rectangle();
    var toolbar:Rectangle;
    static inline final TOOL_HEIGHT = 44;

    public function new(layout:VirtualPointerLayout, actions:Array<VirtualPointerAction>, viewport:Rectangle, onClose:Void->Void) {
        super();
        this.model = layout;
        this.actions = actions.copy();
        this.surfaceWidth = Math.max(1, viewport.width);
        this.surfaceHeight = Math.max(1, viewport.height);
        this.onClose = onClose;
        draft = VirtualPointerLayout.copyItems(layout.controls);
        mouseEnabled = false;
        mouseChildren = false;
        redraw();
    }

    public function layout(width:Float, height:Float):Void {
        activeTouch = -1;
        pressedTool = -1;
        final nextWidth = Math.max(1, width);
        final nextHeight = Math.max(1, height);
        if (surfaceWidth == nextWidth && surfaceHeight == nextHeight) return;
        surfaceWidth = nextWidth;
        surfaceHeight = nextHeight;
        redraw();
    }

    /** type is begin, move, end or cancel; coordinates are in stage space. */
    public function handleTouch(type:String, touchId:Int, stageX:Float, stageY:Float):Void {
        if (type == 'begin') {
            if (activeTouch != -1) return;
            if (choosingKey) { keyAt(stageX, stageY); return; }
            if (stageY >= dockY() && stageY < dockY() + TOOL_HEIGHT * 2 + 24) {
                pressedTool = toolIndexAt(stageX, stageY);
                if (pressedTool >= 0) activeTouch = touchId;
                return;
            }
            final previousSelection = selected;
            selected = null;
            var i = draft.length;
            while (i-- > 0) {
                var item = draft[i];
                var rect = boundsFor(item);
                if (rect.contains(stageX, stageY)) {
                    selected = item;
                    activeTouch = touchId;
                    offsetX = stageX - rect.x;
                    offsetY = stageY - rect.y;
                    lastDragX = stageX;
                    lastDragY = stageY;
                    break;
                }
            }
            if (selected != previousSelection) redraw();
        } else if (touchId == activeTouch) {
            if ((type == 'move' || type == 'end') && pressedTool < 0 && selected != null)
                moveSelection(stageX, stageY);
            if (type == 'end' || type == 'cancel') {
                var tool = pressedTool;
                activeTouch = -1;
                pressedTool = -1;
                if (type == 'end' && tool >= 0 && tool == toolIndexAt(stageX, stageY)) useTool(tool);
            }
        }
    }

    function moveSelection(stageX:Float, stageY:Float):Void {
        if (stageX == lastDragX && stageY == lastDragY) return;
        lastDragX = stageX;
        lastDragY = stageY;
        final x = clamp((stageX - offsetX) / surfaceWidth, 0, 1 - selected.width);
        final y = clamp((stageY - offsetY) / surfaceHeight, 0, 1 - selected.height);
        if (selected.x == x && selected.y == y) return;
        selected.x = x;
        selected.y = y;
        final view = itemViews.get(selected);
        if (view != null) {
            final rect = boundsFor(selected);
            view.x = rect.x;
            view.y = rect.y;
        }
    }

    function toolIndexAt(x:Float, stageY:Float):Int {
        var y = stageY - dockY();
        if (x < 0 || x >= surfaceWidth || y < 0 || y >= TOOL_HEIGHT * 2) return -1;
        var column = Std.int(x / (surfaceWidth / 6));
        return column + (y < TOOL_HEIGHT ? 0 : 6);
    }

    function useTool(tool:Int):Void {
        status = 'Drag a control to move it';
        switch (tool) {
            case 0: choosingKey = true; keyPage = Std.int(actionIndex / KEYS_PER_PAGE);
            case 1: dockBottom = !dockBottom;
            case 2: addControl();
            case 3: if (selected != null) selected.visible = !selected.visible;
            case 4: if (selected != null) { draft.remove(selected); selected = null; }
            case 5: draft = VirtualPointerLayout.copyItems(VirtualPointerLayout.defaultControls()); selected = null;
            case 6: adjustAlpha(-0.1);
            case 7: adjustAlpha(0.1);
            case 8: adjustSize(-0.01);
            case 9: adjustSize(0.01);
            case 10: onClose(); return;
            case 11:
                if (model.saveControls(draft)) { onClose(); return; }
                status = 'Save failed';
        }
        redraw();
    }
    function addControl():Void {
        if (actions.length == 0) return;
        if (draft.length >= VirtualPointerLayout.MAX_CONTROLS) { status = 'Maximum 24 controls'; return; }
        var index = 0;
        var id:String;
        do { id = 'custom-' + index++; } while (hasId(id));
        selected = {id: id, action: actions[actionIndex].action, x: 0.4, y: 0.4, width: 0.15, height: 0.08, alpha: 1, visible: true};
        draft.push(selected);
    }
    function hasId(id:String):Bool {
        for (item in draft) if (item.id == id) return true;
        return false;
    }
    function adjustAlpha(delta:Float):Void if (selected != null) selected.alpha = clamp(selected.alpha + delta, 0.1, 1);
    function adjustSize(delta:Float):Void if (selected != null) {
        selected.width = clamp(selected.width + delta, 0.02, 1 - selected.x);
        selected.height = clamp(selected.height + delta, 0.02, 1 - selected.y);
    }
    function redraw():Void {
        removeChildren();
        graphics.clear();
        itemViews = new ObjectMap();
        graphics.beginFill(0x000000, 0.35); graphics.drawRect(0, 0, surfaceWidth, surfaceHeight); graphics.endFill();
        viewport.setTo(0, 0, surfaceWidth, surfaceHeight);
        toolbar = VirtualPointerPanel.toolbarBounds(surfaceWidth, surfaceHeight);
        graphics.beginFill(0x777777, 0.55); graphics.drawRect(toolbar.x, toolbar.y, toolbar.width, toolbar.height); graphics.endFill();
        for (item in draft) {
            var rect = boundsFor(item);
            var box = new Sprite();
            box.graphics.lineStyle(item == selected ? 3 : 1, 0x000000);
            box.graphics.beginFill(0xffffff, item.visible ? item.alpha : 0.25);
            box.graphics.drawRect(0, 0, rect.width, rect.height);
            box.graphics.endFill();
            box.x = rect.x; box.y = rect.y;
            itemViews.set(item, box);
            label(box, actionLabel(item.action) + (item.visible ? '' : ' (hidden)'), rect.width, rect.height);
            addChild(box);
        }
        var current = actions.length > 0 ? actions[actionIndex].label : 'None';
        var labels = ['Keys', 'Dock', 'Add', 'Show/Hide', 'Remove', 'Reset', 'Alpha -', 'Alpha +', 'Size -', 'Size +', 'Cancel', 'Save'];
        for (i in 0...labels.length) {
            var button = new Sprite();
            var w = surfaceWidth / 6;
            button.x = (i % 6) * w; button.y = dockY() + Std.int(i / 6) * TOOL_HEIGHT;
            button.graphics.lineStyle(1, 0x000000); button.graphics.beginFill(0xffffff);
            button.graphics.drawRect(0, 0, w, TOOL_HEIGHT); button.graphics.endFill();
            label(button, labels[i], w, TOOL_HEIGHT); addChild(button);
        }
        var details = selected == null ? 'Select a control' : 'Alpha ' + Math.round(selected.alpha * 100) + '%  Size ' + Math.round(selected.width * 100) + '% x ' + Math.round(selected.height * 100) + '%';
        var info = new Sprite(); info.y = dockY() + TOOL_HEIGHT * 2;
        info.graphics.beginFill(0xffffff); info.graphics.drawRect(0, 0, surfaceWidth, 24); info.graphics.endFill();
        label(info, current + ' | ' + details + ' | ' + status, surfaceWidth, 24); addChild(info);
        if (choosingKey) drawKeyPicker();
    }
    function boundsFor(item:VirtualPointerLayoutItem):Rectangle {
        return VirtualPointerPanel.controlBounds(item, viewport, toolbar, itemBounds);
    }

    function dockY():Float return dockBottom ? Math.max(0, surfaceHeight - TOOL_HEIGHT * 2 - 24) : 0;

    function keyAt(x:Float, y:Float):Void {
        if (y < TOOL_HEIGHT) {
            var column = Std.int(x / (surfaceWidth / 3));
            var pages = Std.int(Math.max(1, Math.ceil(actions.length / KEYS_PER_PAGE)));
            if (column == 0) keyPage = (keyPage + pages - 1) % pages;
            else if (column == 1) keyPage = (keyPage + 1) % pages;
            else choosingKey = false;
        } else {
            var gridHeight = Math.max(1, surfaceHeight - TOOL_HEIGHT);
            var col = Std.int(x / (surfaceWidth / 4));
            var row = Std.int((y - TOOL_HEIGHT) / (gridHeight / 4));
            if (col >= 0 && col < 4 && row >= 0 && row < 4) {
                var index = keyPage * KEYS_PER_PAGE + row * 4 + col;
                if (index < actions.length) { actionIndex = index; choosingKey = false; }
            }
        }
        redraw();
    }

    function drawKeyPicker():Void {
        var panel = new Sprite();
        panel.graphics.beginFill(0xffffff); panel.graphics.drawRect(0, 0, surfaceWidth, surfaceHeight); panel.graphics.endFill();
        addChild(panel);
        var pages = Std.int(Math.max(1, Math.ceil(actions.length / KEYS_PER_PAGE)));
        var header = ['Previous', 'Next', 'Close'];
        for (i in 0...3) drawPickerCell(panel, i * surfaceWidth / 3, 0, surfaceWidth / 3, TOOL_HEIGHT,
            header[i] + (i == 1 ? ' ' + (keyPage + 1) + '/' + pages : ''));
        var cellWidth = surfaceWidth / 4;
        var cellHeight = Math.max(1, surfaceHeight - TOOL_HEIGHT) / 4;
        for (i in 0...KEYS_PER_PAGE) {
            var index = keyPage * KEYS_PER_PAGE + i;
            drawPickerCell(panel, (i % 4) * cellWidth, TOOL_HEIGHT + Std.int(i / 4) * cellHeight,
                cellWidth, cellHeight, index < actions.length ? actions[index].label : '');
        }
    }

    function drawPickerCell(parent:Sprite, x:Float, y:Float, width:Float, height:Float, text:String):Void {
        var cell = new Sprite(); cell.x = x; cell.y = y;
        cell.graphics.lineStyle(1, 0x000000); cell.graphics.beginFill(0xffffff);
        cell.graphics.drawRect(0, 0, width, height); cell.graphics.endFill();
        label(cell, text, width, height); parent.addChild(cell);
    }
    function actionLabel(action:String):String {
        for (entry in actions) if (entry.action == action) return entry.label;
        return StringTools.startsWith(action, 'key:') ? action.substr(4) : action;
    }
    function label(parent:Sprite, text:String, width:Float, height:Float):Void {
        var field = new TextField();
        field.defaultTextFormat = new TextFormat('_sans', 13, 0x000000, false, null, null, null, null, 'center');
        field.width = Math.max(1, width); field.height = Math.max(1, height);
        field.text = text; field.selectable = false; field.mouseEnabled = false;
        parent.addChild(field);
    }
    static function clamp(value:Float, min:Float, max:Float):Float return Math.max(min, Math.min(max, value));
}
#end
