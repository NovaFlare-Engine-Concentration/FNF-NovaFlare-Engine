package mobile.input;

#if (mobile && FLX_MOUSE)
import mobile.input.VirtualPointerEditorStyle as Style;
import mobile.input.VirtualPointerLayoutEditor.VirtualPointerAction;
import mobile.input.VirtualPointerLayout.VirtualPointerLayoutItem;
import openfl.display.Graphics;
import openfl.display.Sprite;
import openfl.geom.Rectangle;
import openfl.text.TextFormatAlign;

enum VirtualPointerEditorCommand
{
    ToggleMenu;
    OpenPicker;
    ClosePicker;
    PreviousKeys;
    NextKeys;
    AddControl(index:Int);
    SelectControl(index:Int);
    ToggleVisibility(index:Int);
    AdjustOpacity(delta:Float);
    AdjustSize(delta:Float);
    RemoveControl;
    ResetControls;
    Cancel;
    Save;
}

class VirtualPointerEditorMenu extends Sprite
{
    static inline final MARGIN = 22;
    static inline final HEADER_HEIGHT = 72;
    static inline final ROW_HEIGHT = 62;
    static inline final ROW_PITCH = 72;
    static inline final KEYS_PER_PAGE = 16;

    public var expanded(default, null):Bool = true;
    public var inPicker(get, never):Bool;

    final style:Style;
    final actions:Array<VirtualPointerAction>;
    final left = new Rectangle();
    final right = new Rectangle();
    final toggle = new Rectangle();
    final listArea = new Rectangle();
    final targets:Array<PointerEditorTarget> = [];
    var listContent:Sprite;
    var itemCount:Int = 0;
    var scrollTop:Float = 0;
    var touchX:Float = 0;
    var touchY:Float = 0;
    var scrollStart:Float = 0;
    var touchOnList:Bool = false;
    var dragged:Bool = false;
    var pressed:Null<VirtualPointerEditorCommand>;
    var pickerPage:Int = -1;
    var pages(get, never):Int;

    public function new(style:Style, actions:Array<VirtualPointerAction>)
    {
        super();
        this.style = style;
        this.actions = actions;
        mouseEnabled = mouseChildren = false;
    }

    inline function get_inPicker():Bool return pickerPage >= 0;
    inline function get_pages():Int return Std.int(Math.max(1, Math.ceil(actions.length / KEYS_PER_PAGE)));

    public function layout(stageWidth:Float, stageHeight:Float):Void
    {
        scaleX = scaleY = Math.min(stageHeight / 610, stageWidth / 960);
        final width = stageWidth / scaleX;
        final height = stageHeight / scaleY;
        final sideWidth = Math.min(330, width * 0.31);
        left.setTo(MARGIN, MARGIN, sideWidth, height - 2 * MARGIN);
        right.setTo(width - MARGIN - sideWidth, MARGIN, sideWidth, left.height);
        toggle.setTo((width - 56) * 0.5, MARGIN, 56, 48);
        listArea.setTo(right.x + 14, right.y + HEADER_HEIGHT + 12, right.width - 28, right.height - HEADER_HEIGHT - 93);
    }

    public function draw(items:Array<VirtualPointerLayoutItem>, selected:VirtualPointerLayoutItem, status:String):Void
    {
        removeChildren();
        graphics.clear();
        targets.resize(0);
        listContent = null;
        itemCount = items.length;
        if (inPicker)
        {
            drawKeyPicker();
            return;
        }

        drawToggle();
        if (!expanded) return;
        drawEditorPane(selected, status);
        drawControlsPane(items, selected);
    }

    public function toggleMenu():Void expanded = !expanded;
    public function openPicker():Void pickerPage = 0;
    public function closePicker():Void pickerPage = -1;
    public function changePage(offset:Int):Void pickerPage = (pickerPage + offset + pages) % pages;

    public function revealLastControl():Void
        scrollTop = Math.POSITIVE_INFINITY;

    public function resetScroll():Void
        scrollTop = 0;

    public function beginTouch(stageX:Float, stageY:Float):Bool
    {
        final x = stageX / scaleX;
        final y = stageY / scaleY;
        if (!inPicker && !toggle.contains(x, y) && !(expanded && (left.contains(x, y) || right.contains(x, y))))
            return false;

        touchX = x;
        touchY = y;
        touchOnList = !inPicker && expanded && listArea.contains(x, y);
        scrollStart = scrollTop;
        dragged = false;
        pressed = actionAt(x, y);
        return true;
    }

    public function moveTouch(stageX:Float, stageY:Float):Void
    {
        final dx = stageX / scaleX - touchX;
        final dy = stageY / scaleY - touchY;
        if (!dragged && dx * dx + dy * dy > 9 * 9) dragged = true;
        if (dragged && touchOnList) setScroll(scrollStart - dy);
    }

    public function endTouch(stageX:Float, stageY:Float):Null<VirtualPointerEditorCommand>
    {
        moveTouch(stageX, stageY);
        final release = actionAt(stageX / scaleX, stageY / scaleY);
        final action = !dragged && pressed != null && release != null && Type.enumEq(pressed, release) ? pressed : null;
        pressed = null;
        return action;
    }

    function actionAt(x:Float, y:Float):Null<VirtualPointerEditorCommand>
    {
        for (target in targets)
            if (target.area.contains(x, y)) return target.command;
        if (!inPicker && expanded && listArea.contains(x, y))
        {
            final offset = y - listArea.y + scrollTop;
            final index = Std.int(offset / ROW_PITCH);
            if (index < itemCount && offset % ROW_PITCH < ROW_HEIGHT)
                return x >= listArea.right - 66 ? ToggleVisibility(index) : SelectControl(index);
        }
        return null;
    }

    function drawToggle():Void
    {
        Style.roundRect(graphics, toggle, {color: Style.INK, alpha: 0.94, diameter: 28});
        targets.push({area: toggle, command: ToggleMenu});
        final x = toggle.x + toggle.width * 0.5;
        final y = toggle.y + toggle.height * 0.5;
        graphics.lineStyle(2.5, Style.WHITE);
        for (line in -1...2)
        {
            graphics.moveTo(x - 11, y + line * 6);
            graphics.lineTo(x + (expanded ? 2 : 11), y + line * 6);
        }
        if (expanded)
        {
            graphics.moveTo(x + 12, y - 6);
            graphics.lineTo(x + 7, y);
            graphics.lineTo(x + 12, y + 6);
        }
        graphics.lineStyle();
    }

    function drawEditorPane(selected:VirtualPointerLayoutItem, status:String):Void
    {
        drawPane(left, text('editor'));
        final x = left.x + 14;
        final width = left.width - 28;
        final y = left.y + HEADER_HEIGHT + 12;
        if (selected != null)
        {
            final size = Math.round(selected.width * 100) + '% x ' + Math.round(selected.height * 100) + '%';
            drawAdjustment(new Rectangle(x, y, width, 84), {
                name: text('size'), value: size, decrease: AdjustSize(-0.01), increase: AdjustSize(0.01)
            });
            drawAdjustment(new Rectangle(x, y + 94, width, 84), {
                name: text('opacity'), value: Math.round(selected.alpha * 100) + '%',
                decrease: AdjustOpacity(-0.1), increase: AdjustOpacity(0.1)
            });
            button(text('remove'), new Rectangle(x, y + 188, width, 52), RemoveControl);
        }
        else
        {
            final empty = new Rectangle(x, y, width, 84);
            Style.roundRect(graphics, empty, {color: Style.CARD});
            style.label(this, text('select'), empty, {size: 21, color: Style.MUTED});
        }
        button(text('reset'), new Rectangle(x, y + 250, width, 52), ResetControls);
        if (status != null)
            style.label(this, status, new Rectangle(x, left.bottom - 108, width, 27), {size: 18, color: Style.PRIMARY});
        final half = (width - 8) * 0.5;
        button(text('cancel'), new Rectangle(x, left.bottom - 69, half, 55), Cancel, {pill: true});
        button(text('save'), new Rectangle(x + half + 8, left.bottom - 69, half, 55), Save, {primary: true, pill: true});
    }

    function drawAdjustment(area:Rectangle, adjustment:PointerEditorAdjustment):Void
    {
        Style.roundRect(graphics, area, {color: Style.CARD});
        final x = area.x + 14;
        final textWidth = area.width - 128;
        style.label(this, adjustment.name, new Rectangle(x, area.y + 9, textWidth, 34), {size: 22, align: LEFT});
        style.label(this, adjustment.value, new Rectangle(x, area.y + 43, textWidth, 26),
            {size: 17, align: LEFT, color: Style.MUTED});
        button('-', new Rectangle(area.right - 107, area.y + 18, 42, 48), adjustment.decrease, {tint: true});
        button('+', new Rectangle(area.right - 57, area.y + 18, 42, 48), adjustment.increase, {tint: true});
    }

    function drawPane(area:Rectangle, title:String):Void
    {
        final shadow = new Rectangle(area.x, area.y + 4, area.width, area.height);
        Style.roundRect(graphics, shadow, {color: Style.INK, alpha: 0.25, diameter: 38});
        Style.roundRect(graphics, area, {color: Style.PANEL, diameter: 38});
        style.label(this, title, new Rectangle(area.x + 14, area.y, area.width - 28, HEADER_HEIGHT), {size: 28});
        graphics.beginFill(Style.LINE);
        graphics.drawRect(area.x + 16, area.y + HEADER_HEIGHT, area.width - 32, 1);
        graphics.endFill();
    }

    function drawControlsPane(items:Array<VirtualPointerLayoutItem>, selected:VirtualPointerLayoutItem):Void
    {
        drawPane(right, text('controls'));
        final clip = new Sprite();
        clip.x = listArea.x;
        clip.y = listArea.y;
        clip.scrollRect = new Rectangle(0, 0, listArea.width, listArea.height);
        addChild(clip);
        listContent = new Sprite();
        clip.addChild(listContent);
        if (items.length == 0)
            style.label(listContent, text('empty'), new Rectangle(0, 0, listArea.width, ROW_HEIGHT), {size: 20, color: Style.MUTED});
        for (index => item in items)
            drawControl(item, index * ROW_PITCH, item == selected);
        setScroll(scrollTop);
        if (actions.length > 0)
            button(text('add'), new Rectangle(listArea.x, right.bottom - 69, listArea.width, 55), OpenPicker, {primary: true, pill: true});
    }

    function drawControl(item:VirtualPointerLayoutItem, y:Float, selected:Bool):Void
    {
        final area = new Rectangle(0, y, listArea.width, ROW_HEIGHT);
        final ink = listContent.graphics;
        Style.roundRect(ink, area, {color: selected ? Style.TINT : Style.CARD, stroke: selected ? Style.PRIMARY : null});
        style.label(listContent, VirtualPointerEditorText.actionLabel(item.action, VirtualPointerPanel.actionLabel(item.action) ?? item.action),
            new Rectangle(17, y, listArea.width - 92, ROW_HEIGHT), {size: 22, align: LEFT, color: item.visible ? Style.INK : Style.MUTED});
        drawVisibility(ink, listArea.width - 33, y + ROW_HEIGHT * 0.5, item.visible);
    }

    function drawVisibility(ink:Graphics, x:Float, y:Float, visible:Bool):Void
    {
        ink.lineStyle(2, visible ? Style.PRIMARY : Style.MUTED);
        ink.moveTo(x - 13, y);
        ink.curveTo(x, y - 17, x + 13, y);
        ink.curveTo(x, y + 17, x - 13, y);
        ink.drawCircle(x, y, 4);
        if (!visible)
        {
            ink.moveTo(x - 10, y + 10);
            ink.lineTo(x + 10, y - 10);
        }
        ink.lineStyle();
    }

    function setScroll(value:Float):Void
    {
        final contentHeight = itemCount * ROW_PITCH - (ROW_PITCH - ROW_HEIGHT);
        scrollTop = Math.max(0, Math.min(value, contentHeight - listArea.height));
        if (listContent != null) listContent.y = -scrollTop;
    }

    function drawKeyPicker():Void
    {
        final width = Math.min(720, right.right - left.x - 40);
        final area = new Rectangle((right.right + left.x - width) * 0.5, left.y, width, left.height);
        drawPane(area, text('choose'));
        final gap = 10;
        final cellWidth = (area.width - 28 - gap * 3) / 4;
        final cellHeight = (area.height - HEADER_HEIGHT - 103 - gap * 3) / 4;
        for (cell in 0...KEYS_PER_PAGE)
        {
            final index = pickerPage * KEYS_PER_PAGE + cell;
            if (index >= actions.length) break;
            final x = area.x + 14 + (cell % 4) * (cellWidth + gap);
            final y = area.y + HEADER_HEIGHT + 12 + Std.int(cell / 4) * (cellHeight + gap);
            final action = actions[index];
            button(VirtualPointerEditorText.actionLabel(action.action, action.label), new Rectangle(x, y, cellWidth, cellHeight),
                AddControl(index));
        }
        drawPickerFooter(area);
    }

    function drawPickerFooter(area:Rectangle):Void
    {
        final width = (area.width - 48) / 4;
        final y = area.bottom - 69;
        final x = area.x + 14;
        if (pages > 1)
        {
            button(text('previous'), new Rectangle(x, y, width, 55), PreviousKeys, {pill: true});
            button(text('next'), new Rectangle(x + 2 * (width + 7), y, width, 55), NextKeys, {pill: true});
            style.label(this, (pickerPage + 1) + ' / ' + pages, new Rectangle(x + width + 7, y, width, 55), {size: 19, color: Style.MUTED});
        }
        button(text('close'), new Rectangle(area.right - width - 14, y, width, 55), ClosePicker, {primary: true, pill: true});
    }

    function button(value:String, area:Rectangle, command:VirtualPointerEditorCommand, ?options:PointerEditorButton):Void
    {
        final primary = options?.primary == true;
        Style.roundRect(graphics, area, {
            color: primary ? Style.PRIMARY : (options?.tint == true ? Style.TINT : Style.CARD),
            diameter: options?.pill == true ? area.height : 24
        });
        style.label(this, value, area, {size: 21, color: primary ? Style.WHITE : Style.INK});
        targets.push({area: area, command: command});
    }

    inline function text(key:String):String return VirtualPointerEditorText.get(key);
}

private typedef PointerEditorTarget = {
    final area:Rectangle;
    final command:VirtualPointerEditorCommand;
}

private typedef PointerEditorAdjustment = {
    final name:String;
    final value:String;
    final decrease:VirtualPointerEditorCommand;
    final increase:VirtualPointerEditorCommand;
}

private typedef PointerEditorButton = {
    @:optional final primary:Bool;
    @:optional final pill:Bool;
    @:optional final tint:Bool;
}
#end
