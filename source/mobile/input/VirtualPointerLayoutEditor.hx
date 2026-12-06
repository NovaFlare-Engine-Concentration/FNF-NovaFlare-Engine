package mobile.input;

#if (mobile && FLX_MOUSE)
import haxe.ds.ObjectMap;
import mobile.input.VirtualPointerEditorMenu.VirtualPointerEditorCommand;
import mobile.input.VirtualPointerEditorStyle as Style;
import mobile.input.VirtualPointerLayout.VirtualPointerLayoutItem;
import openfl.display.Sprite;
import openfl.geom.Rectangle;

typedef VirtualPointerAction = { final action:String; final label:String; }

class VirtualPointerLayoutEditor extends Sprite
{
    final model:VirtualPointerLayout;
    final actions:Array<VirtualPointerAction>;
    final onClose:Void->Void;
    final style = new Style();
    final preview = new Sprite();
    final menu:VirtualPointerEditorMenu;
    final itemViews = new ObjectMap<VirtualPointerLayoutItem, Sprite>();
    final viewport = new Rectangle();
    final itemBounds = new Rectangle();
    var toolbar:Rectangle;
    var draft:Array<VirtualPointerLayoutItem>;
    var selected:VirtualPointerLayoutItem;
    var status:String;
    var activeTouch:Int = -1;
    var menuTouch:Bool = false;
    var offsetX:Float;
    var offsetY:Float;
    var lastDragX:Float;
    var lastDragY:Float;

    public function new(layout:VirtualPointerLayout, actions:Array<VirtualPointerAction>, viewport:Rectangle, onClose:Void->Void)
    {
        super();
        model = layout;
        this.actions = actions.copy();
        this.onClose = onClose;
        draft = VirtualPointerLayout.copyItems(layout.controls);
        selected = draft[0];
        menu = new VirtualPointerEditorMenu(style, this.actions);
        mouseEnabled = mouseChildren = false;
        addChild(preview);
        addChild(menu);
        this.layout(viewport.width, viewport.height);
    }

    public function layout(width:Float, height:Float):Void
    {
        activeTouch = -1;
        menuTouch = false;
        width = Math.max(1, width);
        height = Math.max(1, height);
        if (viewport.width == width && viewport.height == height) return;

        viewport.setTo(0, 0, width, height);
        toolbar = VirtualPointerPanel.toolbarBounds(width, height);
        menu.layout(width, height);
        redraw();
    }

    public function handleTouch(type:String, touchId:Int, stageX:Float, stageY:Float):Void
    {
        if (type == 'begin')
        {
            if (activeTouch == -1) beginTouch(touchId, stageX, stageY);
            return;
        }
        if (touchId != activeTouch) return;

        if (type == 'move' || type == 'end')
        {
            if (!menuTouch) moveSelection(stageX, stageY);
            else if (type == 'move') menu.moveTouch(stageX, stageY);
        }
        if (type != 'end' && type != 'cancel') return;
        activeTouch = -1;
        if (menuTouch && type == 'end')
        {
            final command = menu.endTouch(stageX, stageY);
            if (command != null) runCommand(command);
        }
        menuTouch = false;
    }

    function beginTouch(touchId:Int, stageX:Float, stageY:Float):Void
    {
        menuTouch = menu.beginTouch(stageX, stageY);
        if (menuTouch)
        {
            activeTouch = touchId;
            return;
        }

        var index = draft.length;
        while (index-- > 0)
        {
            final item = draft[index];
            final rect = boundsFor(item);
            if (!rect.contains(stageX, stageY)) continue;
            activeTouch = touchId;
            offsetX = stageX - rect.x;
            offsetY = stageY - rect.y;
            lastDragX = stageX;
            lastDragY = stageY;
            if (selected != item)
            {
                selected = item;
                status = null;
                redraw();
            }
            return;
        }
    }

    function moveSelection(stageX:Float, stageY:Float):Void
    {
        if (selected == null || (stageX == lastDragX && stageY == lastDragY)) return;
        lastDragX = stageX;
        lastDragY = stageY;
        selected.x = clamp((stageX - offsetX) / viewport.width, 0, 1 - selected.width);
        selected.y = clamp((stageY - offsetY) / viewport.height, 0, 1 - selected.height);
        final view = itemViews.get(selected);
        final rect = boundsFor(selected);
        view.x = rect.x;
        view.y = rect.y;
    }

    function runCommand(command:VirtualPointerEditorCommand):Void
    {
        status = null;
        switch (command)
        {
            case ToggleMenu: menu.toggleMenu();
            case OpenPicker: openPicker();
            case ClosePicker: menu.closePicker();
            case PreviousKeys: menu.changePage(-1);
            case NextKeys: menu.changePage(1);
            case AddControl(index): addControl(index);
            case SelectControl(index): selected = draft[index];
            case ToggleVisibility(index):
                selected = draft[index];
                selected.visible = !selected.visible;
            case AdjustOpacity(delta): if (selected != null) selected.alpha = clamp(selected.alpha + delta, 0.1, 1);
            case AdjustSize(delta): adjustSize(delta);
            case RemoveControl:
                draft.remove(selected);
                selected = null;
            case ResetControls:
                draft = VirtualPointerLayout.copyItems(VirtualPointerLayout.defaultControls());
                selected = draft[0];
                menu.resetScroll();
            case Cancel: onClose(); return;
            case Save:
                if (model.saveControls(draft)) { onClose(); return; }
                status = VirtualPointerEditorText.get('saveFailed');
        }
        redraw();
    }

    function openPicker():Void
    {
        if (draft.length >= VirtualPointerLayout.MAX_CONTROLS)
            status = VirtualPointerEditorText.get('limit', [VirtualPointerLayout.MAX_CONTROLS]);
        else
            menu.openPicker();
    }

    function addControl(index:Int):Void
    {
        var counter = 0;
        var id:String;
        do { id = 'custom-' + counter++; } while (hasId(id));
        selected = {id: id, action: actions[index].action, x: 0.425, y: 0.46, width: 0.15, height: 0.08, alpha: 1, visible: true};
        draft.push(selected);
        menu.closePicker();
        menu.revealLastControl();
    }

    function hasId(id:String):Bool
    {
        for (item in draft)
            if (item.id == id) return true;
        return false;
    }

    function adjustSize(delta:Float):Void
    {
        if (selected == null) return;
        selected.width = clamp(selected.width + delta, 0.02, 1 - selected.x);
        selected.height = clamp(selected.height + delta, 0.02, 1 - selected.y);
    }

    function redraw():Void
    {
        graphics.clear();
        graphics.beginFill(0x171122, menu.expanded ? 0.38 : 0.17);
        graphics.drawRect(0, 0, viewport.width, viewport.height);
        graphics.endFill();

        preview.removeChildren();
        itemViews.clear();
        preview.alpha = menu.inPicker ? 0.45 : 1;
        for (item in draft) drawPreviewControl(item);
        menu.draw(draft, selected, status);
    }

    function drawPreviewControl(item:VirtualPointerLayoutItem):Void
    {
        final rect = boundsFor(item);
        final view = new Sprite();
        view.x = rect.x;
        view.y = rect.y;
        final local = new Rectangle(0, 0, rect.width, rect.height);
        Style.roundRect(view.graphics, local, {
            color: Style.INK, diameter: 26 * menu.scaleX, alpha: item.visible ? item.alpha * 0.84 : 0.22,
            stroke: item == selected ? 0xCDBAFF : null
        });
        final text = VirtualPointerEditorText.actionLabel(item.action, VirtualPointerPanel.actionLabel(item.action) ?? item.action);
        final size = Std.int(Math.max(5, Math.min(25 * menu.scaleX, local.height * 0.50)));
        style.label(view, text, local, {size: size, color: item.visible ? Style.WHITE : 0xD0C6D8});
        preview.addChild(view);
        itemViews.set(item, view);
    }

    inline function boundsFor(item:VirtualPointerLayoutItem):Rectangle
        return VirtualPointerPanel.controlBounds(item, viewport, toolbar, itemBounds);

    static inline function clamp(value:Float, min:Float, max:Float):Float
        return Math.max(min, Math.min(max, value));
}
#end
