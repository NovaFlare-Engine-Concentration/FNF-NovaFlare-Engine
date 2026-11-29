package general.backend.ui;

class PsychUISlider extends FlxSpriteGroup
{
	public static final CHANGE_EVENT = "slider_change";

	public var bar:FlxSprite;
	public var minText:FlxText;
	public var maxText:FlxText;
	public var valueText:FlxText;
	public var handle:FlxSprite;
	public var label(get, set):String;
	public var labelText:FlxText;

	public var value(default, set):Float = 0;
	public var onChange:Float->Void;
	public var min(default, set):Float = -999;
	public var max(default, set):Float = 999;
	public var decimals(default, set):Int = 2;

	public function new(x:Float = 0, y:Float = 0, callback:Float->Void, def:Float = 0, min:Float = -999, max:Float = 999, wid:Float = 200,
			mainColor:FlxColor = FlxColor.WHITE, handleColor:FlxColor = 0xFFAAAAAA)
	{
		super(x, y);
		this.onChange = callback;

		bar = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
		bar.scale.set(wid, 5);
		bar.updateHitbox();
		bar.color = mainColor;
		add(bar);

		minText = new FlxText(0, 0, 80, '', 8);
		minText.alignment = CENTER;
		minText.color = mainColor;
		add(minText);
		maxText = new FlxText(0, 0, 80, '', 8);
		maxText.alignment = CENTER;
		maxText.color = mainColor;
		add(maxText);
		valueText = new FlxText(0, 0, 80, '', 8);
		valueText.alignment = CENTER;
		valueText.color = handleColor;
		add(valueText);
		labelText = new FlxText(0, 0, wid, '', 8);
		labelText.alignment = CENTER;
		add(labelText);

		handle = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
		handle.scale.set(5, 15);
		handle.updateHitbox();
		handle.color = handleColor;
		add(handle);

		this.min = min;
		this.max = max;
		this.value = def;
		_updatePositions();
		forceNextUpdate = true;
	}

	public var movingHandle:Bool = false;
	public var forceNextUpdate:Bool = false;
	public var broadcastSliderEvent:Bool = true;
	final pointerPosition = new FlxPoint();

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		final mouse = FlxG.mouse;
		final view = camera ?? FlxG.camera;
		final force = forceNextUpdate;
		forceNextUpdate = false;
		if (mouse.justPressed)
			movingHandle = mouse.overlaps(bar, view) || mouse.overlaps(handle, view);
		if (movingHandle && (mouse.pressed || mouse.justReleased) && (mouse.justMoved || mouse.justPressed || mouse.justReleased || force))
			updateDraggedValue(view);
		if (!mouse.pressed)
			movingHandle = false;
	}

	function updateDraggedValue(view:FlxCamera):Void
	{
		if (bar.width <= 0)
			return;
		FlxG.mouse.getViewPosition(view, pointerPosition);
		final worldX = pointerPosition.x + view.scroll.x * bar.scrollFactor.x;
		final progress = FlxMath.bound((worldX - bar.x) / bar.width, 0, 1);
		final nextValue = min + (max - min) * progress;
		if (value == nextValue)
			return;
		final lastRounded = FlxMath.roundDecimal(value, decimals);
		value = nextValue;
		final rounded = FlxMath.roundDecimal(value, decimals);
		if (onChange != null && rounded != lastRounded)
		{
			onChange(rounded);
			if (broadcastSliderEvent)
				PsychUIEventHandler.event(CHANGE_EVENT, this);
		}
	}

	function _updatePositions()
	{
		minText.x = bar.x - minText.width / 2;
		maxText.x = bar.x + bar.width - maxText.width / 2;
		valueText.x = bar.x + bar.width / 2 - valueText.width / 2;

		labelText.x = bar.x + bar.width / 2 - labelText.width / 2;
		if (label.length > 0)
			bar.y = labelText.y + 24;

		minText.y = maxText.y = valueText.y = bar.y + 12;

		_updateHandleX();
		handle.y = bar.y + bar.height / 2 - handle.height / 2;
	}

	function _updateHandleX()
	{
		final rounded = FlxMath.bound(FlxMath.roundDecimal(value, decimals), min, max);
		final offset = min == max ? 0 : FlxMath.remapToRange(rounded, min, max, 0, bar.width);
		final nextX = bar.x - handle.width / 2 + offset;
		if (handle.x != nextX)
			handle.x = nextX;
	}

	function set_decimals(v:Int)
	{
		decimals = v;
		minText.text = Std.string(FlxMath.roundDecimal(min, decimals));
		maxText.text = Std.string(FlxMath.roundDecimal(max, decimals));
		valueText.text = Std.string(FlxMath.roundDecimal(value, decimals));
		if (this.onChange != null)
			this.onChange(FlxMath.roundDecimal(v, decimals));
		_updatePositions();
		return decimals;
	}

	function set_min(v:Float)
	{
		if (v > max)
			max = v;
		min = v;
		minText.text = Std.string(FlxMath.roundDecimal(min, decimals));
		_updateHandleX();
		return min;
	}

	function set_max(v:Float)
	{
		if (v < min)
			min = v;
		max = v;
		maxText.text = Std.string(FlxMath.roundDecimal(max, decimals));
		_updateHandleX();
		return max;
	}

	function set_value(v:Float)
	{
		value = Math.max(min, Math.min(max, v));
		final label = Std.string(FlxMath.roundDecimal(value, decimals));
		if (valueText.text != label)
			valueText.text = label;
		_updateHandleX();
		return value;
	}

	function set_label(v:String)
	{
		labelText.text = v;
		_updatePositions();
		return labelText.text;
	}

	function get_label()
		return labelText.text;
}
