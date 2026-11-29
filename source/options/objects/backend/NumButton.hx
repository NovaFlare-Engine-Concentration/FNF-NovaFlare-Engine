package options.objects.backend;

import openfl.display.Shape;
import openfl.display.BitmapData;

class NumButton extends FlxSpriteGroup {

    var follow:Option;

    var innerX:Float; //该摁键在option的x
    var innerY:Float; //该摁键在option的y

    public var deleteButton:FlxSprite;
    public var addButton:FlxSprite;

    public var moveBG:Rect;
    public var moveDis:Rect;
    public var rod:Rect;
	
    var max(get, never):Float;
    var min(get, never):Float;

    inline function get_max():Float return follow.maxValue;
    inline function get_min():Float return follow.minValue;

    public function new(X:Float, Y:Float, width:Float, height:Float, follow:Option) {
        super(X, Y);

        this.follow = follow;
        innerX = X;
        innerY = Y;

        deleteButton = new FlxSprite();
        deleteButton.loadGraphic(createButton(height * 0.75, 0xFF6363, '-'));
        deleteButton.antialiasing = ClientPrefs.data.antialiasing;
        deleteButton.y += (height - deleteButton.height) / 2;
        add(deleteButton);

        addButton = new FlxSprite();
        addButton.loadGraphic(createButton(height * 0.75, 0x63FF75, '+'));
        addButton.antialiasing = ClientPrefs.data.antialiasing;
        addButton.x += width - addButton.width;
        addButton.y += (height - addButton.height) / 2;
        add(addButton);

        moveBG = new Rect(deleteButton.width * 1.2, 
                         0, 
                         width - (deleteButton.width + addButton.width) * 1.2, 
                         deleteButton.height * 0.5, 
                         deleteButton.height * 0.5 * 0.5, 
                         deleteButton.height * 0.5 * 0.5,
                         0xFF000000,
                         0.4
                         );
        moveBG.y += (height - moveBG.height) / 2;
        add(moveBG);

        moveDis = new Rect(deleteButton.width * 1.2, 
                         0, 
                         width - (deleteButton.width + addButton.width) * 1.2, 
                         deleteButton.height * 0.5, 
                         deleteButton.height * 0.5 * 0.5, 
                         deleteButton.height * 0.5 * 0.5,
                         EngineSet.mainColor,
                         1.0
                         );
        moveDis.y += (height - moveDis.height) / 2;
        add(moveDis);

        rod = new Rect(deleteButton.width * 1.2, 
                        0, 
                        height / 10, 
                        deleteButton.height, 
                        height / 10, 
                        height / 10, 
                        0xffffff,
                        1.0
                        );
        rod.y += (height - rod.height) / 2;
        add(rod);

        initData();
    }

    public function initData() {
        var percent = max > min ? (follow.defaultValue - min) / (max - min) : 0;
        rectUpdate(percent);
    }

    public var onFocus:Bool = false;

    static inline final RepeatDelay:Float = 0.3;
    static inline final RepeatInterval:Float = 0.025;
    var holdDirection:Int = 0;
    var nextRepeat:Float = 0;

    override function update(elapsed:Float)
	{
		super.update(elapsed);

        if (max <= min || !follow.allowUpdate)
        {
            clearPointerInput();
            return;
        }

        final mouse = FlxG.mouse;
        if (mouse.justPressed)
        {
            clearPointerInput();
            beginPointerInput();
        }
        if (onFocus && (mouse.pressed || mouse.justReleased))
            onHold();
        else if (holdDirection != 0 && mouse.pressed)
            updateHeldButton(mouse.justPressed ? 0 : elapsed);
        if (!mouse.pressed)
            clearPointerInput();

        updateButtonScale(addButton, holdDirection > 0, elapsed);
        updateButtonScale(deleteButton, holdDirection < 0, elapsed);
	}

    function clearPointerInput():Void
    {
        onFocus = false;
        holdDirection = 0;
    }

    function beginPointerInput():Void
    {
        final state = OptionsState.instance;
        if (Math.abs(state.cataMove.velocity) > 2 || state.mouseEvent.overlaps(state.specBG) || state.mouseEvent.overlaps(state.downBG))
            return;

        final mouse = FlxG.mouse;
        final direction = mouse.overlaps(addButton) ? 1 : mouse.overlaps(deleteButton) ? -1 : 0;
        if (direction != 0)
        {
            holdDirection = direction;
            nextRepeat = RepeatDelay;
            changeData(holdDirection, 1);
        }
        else if (mouse.y > rod.y && mouse.y < rod.y + rod.height && mouse.x > rod.x - rod.width * 4 && mouse.x < rod.x + rod.width * 4)
        {
            onFocus = true;
            lastMouseX = mouse.x;
        }
    }

    function updateHeldButton(elapsed:Float):Void
    {
        final button = holdDirection > 0 ? addButton : deleteButton;
        if (!FlxG.mouse.overlaps(button))
        {
            holdDirection = 0;
            return;
        }
        OptionsState.instance.cataMove.inputAllow = false;
        nextRepeat -= Math.min(elapsed, 0.1);
        if (nextRepeat <= 0)
        {
            final repeats = 1 + Math.floor(-nextRepeat / RepeatInterval);
            nextRepeat += repeats * RepeatInterval;
            changeData(holdDirection, repeats);
        }
    }

    function updateButtonScale(button:FlxSprite, held:Bool, elapsed:Float):Void
    {
        final target = held ? 0.8 : 1.0;
        final current = button.scale.x;
        if (current == target)
            return;
        final value = Math.abs(current - target) < 0.001 ? target : FlxMath.lerp(target, current, Math.exp(-elapsed * 12));
        button.scale.set(value, value);
    }

    var lastMouseX:Float = 0;
    function onHold()
	{
        OptionsState.instance.cataMove.inputAllow = false;
        var deltaX:Float = FlxG.mouse.x - lastMouseX;
        lastMouseX = FlxG.mouse.x;
        if (deltaX == 0) return;

		rod.x += deltaX;

        var startX = follow.followX + follow.innerX + innerX + deleteButton.width * 1.2;
		if (rod.x < startX)
			rod.x = startX;
		if (rod.x + rod.width > startX + moveBG.width)
			rod.x = startX + moveBG.width - rod.width;

		final travel = moveBG.width - rod.width;
		if (travel <= 0)
			return;
		var percent = FlxMath.bound((rod.x - moveBG.x) / travel, 0, 1);
        var outputData = FlxMath.roundDecimal(min + (max - min) * percent, follow.decimals);
        rectUpdate(percent, outputData);
	}

    function changeData(direction:Int, count:Int)
	{
		var outputData:Float = follow.getValue();
		outputData += direction * count * Math.pow(0.1, follow.decimals);

		if (outputData < min)
			outputData = min;
		if (outputData > max)
			outputData = max;

		outputData = FlxMath.roundDecimal(outputData, follow.decimals);
		var percent = (outputData - min) / (max - min);

		rectUpdate(percent, outputData);
	}

    function rectUpdate(percent:Float, ?outputData)
	{
		moveDis._frame.frame.width = moveDis.width * percent;
		if (moveDis._frame.frame.width < 1)
			moveDis._frame.frame.width = 1;
		rod.x = follow.followX + follow.innerX + innerX + deleteButton.width * 1.2 + (moveBG.width - rod.width) * percent;

        if (outputData == null || outputData == follow.getValue()) return;
        follow.setValue(outputData);
		follow.change();
        follow.updateDisText();
	}
    
    private function createButton(size:Float, color:Int, symbol:String) {
        // 绘制按钮背景
        var button = new Shape();
        button.graphics.beginFill(color);
        button.graphics.drawRoundRect(0, 0, size, size, size / 4, size / 4);
        button.graphics.endFill();
        
        // 绘制符号
        button.graphics.lineStyle(3, 0xffffff); // 白色线条，3像素粗
        
        if (symbol == "+") {
            // 绘制加号：横线
            button.graphics.moveTo(size * 0.2, size * 0.5);
            button.graphics.lineTo(size * 0.8, size * 0.5);
            // 绘制加号：竖线
            button.graphics.moveTo(size * 0.5, size * 0.2);
            button.graphics.lineTo(size * 0.5, size * 0.8);
        } else if (symbol == "-") {
            // 绘制减号：横线
            button.graphics.moveTo(size * 0.2, size * 0.5);
            button.graphics.lineTo(size * 0.8, size * 0.5);
        }
        var bitmap:BitmapData = new BitmapData(Std.int(size), Std.int(size), true, 0);
		bitmap.draw(button);
		return bitmap;
    }
}
