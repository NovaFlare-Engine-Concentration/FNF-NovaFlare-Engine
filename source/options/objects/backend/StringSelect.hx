package options.objects.backend;

import flixel.math.FlxRect;

class StringSelect extends FlxSpriteGroup
{
    public var follow:Option;

    public var bg:Rect;
    public var slider:Rect;

    public var options:Array<String>;
    public var optionSprites:Array<ChooseRect>;

    var mainX:Float = 0;
    var mainY:Float = 0;

    public var specX:Float = 0;

    public var currentSelection:Int = 0;
    public var posiData:Float = 0;
    var optionMove:MouseMove;

    public var isOpend(default, set):Bool = false;

    var inputAllowed:Bool = true;
    var layoutY:Float = Math.NaN;
    var layoutOffset:Float = Math.NaN;
    var firstVisible:Int = 0;
    var afterLastVisible:Int = 0;


    public function new(X:Float, Y:Float, width:Float, height:Float, follow:Option)
    {
        super(X, Y);

        mainX = X;
        mainY = Y;

        this.follow = follow;
        this.options = follow.strGroup;

        //这些alpha会在后面出现的时候设置（具体去看stringrect）

        var calcHeight:Float = height;
        if (follow.strGroup.length < 5) calcHeight = calcHeight * (follow.strGroup.length / 5);

        bg = new Rect(0, 0, width, calcHeight, width / 75, width / 75, 0xffffff, 0);
        add(bg);

        var init = 80;

        var calcWidth = width * (init - 2) / init;
        optionSprites = [];
        var displayNames = follow.strDisplayGroup;
        for (i in 0...options.length)
        {
            var disName:String = (displayNames != null && i < displayNames.length) ? displayNames[i] : options[i];
            var option = new ChooseRect(width / 80, 0, calcWidth, height / 5, options[i], disName, i, this);
            add(option);
            optionSprites.push(option);
            option.y = follow.followY + follow.innerY + mainY + i * height / 5; //初始化在state的y
            option.visible = option.active = false;
        }

        // 创建滑块
        var calcWidth = width / init;
        var calcHeight = options.length > 5 ? bg.height * 5 / options.length : bg.height;
        slider = new Rect(width - calcWidth, 0, calcWidth, calcHeight, calcWidth, calcWidth, 0xffffff, 0);
        add(slider);

        var calc = -1 * (height / 5) * (options.length - 5);
        if (optionSprites.length < 5) calc = 0;

        optionMove = new MouseMove(this, 'posiData',
								[calc , 0],
								[
									[follow.followX + follow.innerX + mainX - specX, follow.followX + follow.innerX + mainX - specX + bg.width],
									[follow.y + mainY, follow.y + mainY + bg.height]
								],
                                layoutRows
								);
        optionMove.active = false;
        optionMove.forceUpdateEvent = false;
		OptionsState.instance.addMove(optionMove);
        //optionMove.mouseWheelSensitivity = 10;
    }

    public var allowUpdate:Bool = true;

    override function set_visible(value:Bool):Bool
    {
        final restored = exists && value && !visible;
        final result = super.set_visible(value);
        if (restored)
            restoreViewportRows();
        return result;
    }

    override function set_active(value:Bool):Bool
    {
        final restored = exists && value && !active;
        final result = super.set_active(value);
        if (restored)
            restoreViewportRows();
        return result;
    }

    function set_isOpend(open:Bool):Bool
    {
        isOpend = open;
        if (optionMove != null)
        {
            if (!open)
            {
                optionMove.resetTo(posiData);
                posiData = optionMove.target;
            }
            optionMove.active = open;
        }
        return open;
    }

    public function updateScrollInput(allowPointer:Bool, allowGesture:Bool):Void
    {
        inputAllowed = allowPointer && allowGesture;
        optionMove.inputAllow = allowGesture && isOpend && allowUpdate && follow.follow.visible;
        if (isOpend)
        {
            optionMove.mouseLimit[0][0] = bg.x;
            optionMove.mouseLimit[0][1] = bg.x + bg.width;
            optionMove.mouseLimit[1][0] = bg.y;
            optionMove.mouseLimit[1][1] = bg.y + bg.height;
        }
    }

    public function containsPointer():Bool
    {
        return isOpend && inputAllowed && OptionsState.instance.mouseEvent.overlaps(bg);
    }

    override public function update(elapsed:Float):Void
    {
        layoutRows();
        super.update(elapsed);
    }

    function restoreViewportRows():Void
    {
        if (optionMove == null)
            return;
        // FlxSpriteGroup restores every child when the list or an ancestor reappears.
        for (row in optionSprites)
            row.allowChoose = row.active = row.visible = false;
        firstVisible = afterLastVisible = 0;
        layoutY = layoutOffset = Math.NaN;
        layoutRows();
    }

    function layoutRows():Void
    {
        if (options.length == 0 || bg.height <= 0)
            return;
        final top = bg.y;
        if (layoutY == top && layoutOffset == posiData)
            return;
        layoutY = top;
        layoutOffset = posiData;

        final rowHeight = bg.height / Math.min(5, options.length);
        final first = Std.int(FlxMath.bound(Math.floor(-posiData / rowHeight), 0, options.length));
        final afterLast = Std.int(FlxMath.bound(Math.ceil((bg.height - posiData) / rowHeight), first, options.length));
        for (index in firstVisible...afterLastVisible)
        {
            if (index < first || index >= afterLast)
            {
                final row = optionSprites[index];
                row.allowChoose = row.active = row.visible = false;
            }
        }
        for (index in first...afterLast)
        {
            final row = optionSprites[index];
            row.y = top + index * rowHeight + posiData;
            updateRowClip(row, top, top + bg.height);
        }
        firstVisible = first;
        afterLastVisible = afterLast;

        final bottomLimit = optionMove.moveLimit[0];
        final progress = bottomLimit < 0 ? FlxMath.bound(posiData / bottomLimit, 0, 1) : 0;
        slider.y = top + progress * (bg.height - slider.height);
    }

    function updateRowClip(row:ChooseRect, top:Float, bottom:Float):Void
    {
        final clipTop = Math.max(row.y, top);
        final clipBottom = Math.min(row.y + row.height, bottom);
        final inViewport = clipBottom > clipTop;
        row.visible = visible && inViewport;
        row.active = active && inViewport;
        row.allowChoose = row.visible && row.active;
        if (!inViewport)
            return;

        final clipY = clipTop - row.y;
        final clipHeight = clipBottom - clipTop;
        if (clipY == 0 && clipHeight == row.height)
        {
            if (row.clipRect != null)
                row.clipRect = null;
            return;
        }
        final clip = row.clipRect ?? new FlxRect();
        clip.set(0, clipY, row.width, clipHeight);
        row.clipRect = clip;
    }

    public function updateSelection(index:Int):Void
    {
        for (i in 0...optionSprites.length) {
            if (i == index) optionSprites[i].setAlpha = 0.1;
            else optionSprites[i].setAlpha = 0;
        }
    }
}


class ChooseRect extends FlxSpriteGroup {
    public var bg:Rect;
    public var textDis:FlxText;

    public var optionSort:Int;

    var follow:StringSelect;

    var name:String;
    var displayName:String;

    public var setAlpha:Float = 0;
    var highlightAlpha:Float = 0;

    ///////////////////////////////////////////////////////////////////////////////

    public function new(X:Float, Y:Float, width:Float, height:Float, name:String, displayName:String, sort:Int, follow:StringSelect) {
        super(X, Y);
        this.follow = follow;
        this.name = name;
        this.displayName = displayName;

        optionSort = sort;

        bg = new Rect(0, 0, width, height, height / 5, height / 5, EngineSet.mainColor, 0);
        add(bg);

        textDis = new FlxText(0, 0, 0, displayName, Std.int(height * 0.15));
		textDis.setFormat(Paths.font(Language.get('fontName', 'main') + '.ttf'), Std.int(height * 0.45), 0xffffff, LEFT, FlxTextBorderStyle.OUTLINE, 0xFFFFFFFF);
        textDis.borderStyle = NONE;
		textDis.antialiasing = ClientPrefs.data.antialiasing;
        textDis.y += (height - textDis.height) * 0.5;
		add(textDis);
        textDis.alpha = 0;

        if (name == follow.follow.getValue()) setAlpha = 0.1; //标亮之前的设置
    }

    public var onFocus:Bool = false;
    public var onPress:Bool = false;
    public var onChoose:Bool = false;
    public var allowUpdate:Bool = false;
    public var allowChoose:Bool = false;
    override function update(elapsed:Float) {
        super.update(elapsed);

        if (!follow.allowUpdate || !follow.isOpend || !allowChoose) {
            bg.alpha = highlightAlpha * textDis.alpha;
            return;
        }

        var mouse = OptionsState.instance.mouseEvent;

		onFocus = follow.containsPointer() && mouse.overlaps(bg);

		if (onFocus) {
            highlightAlpha = Math.min(1, highlightAlpha + EngineSet.FPSfix(0.09));

            if (mouse.pressed) {
                onChoose = true;
            }

            if (mouse.justReleased && allowUpdate) {
                follow.follow.setValue(name);
                follow.follow.updateDisText();
                follow.follow.change();
                follow.updateSelection(optionSort);
                follow.follow.stringRect.change(); //关闭设置了喵
            }
        } else {
            highlightAlpha = Math.max(setAlpha, highlightAlpha - EngineSet.FPSfix(0.09));
        }

        bg.alpha = highlightAlpha * textDis.alpha;

	}
}
