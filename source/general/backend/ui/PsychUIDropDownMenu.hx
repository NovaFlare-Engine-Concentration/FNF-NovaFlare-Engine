package general.backend.ui;

import general.backend.ui.PsychUIBox.UIStyleData;
#if FLX_TOUCH
import flixel.input.touch.FlxTouch;
#end

class PsychUIDropDownMenu extends PsychUIInputText
{
	public static final CLICK_EVENT = "dropdown_click";

	public var list(default, set):Array<String> = [];
	public var button:FlxSprite;
	public var onSelect:Int->String->Void;

	public var selectedIndex(default, set):Int = -1;
	public var selectedLabel(default, set):String = null;

	var _curFilter:Array<String>;
	#if FLX_TOUCH
	static inline final TouchStep:Float = 10;
	var touchId:Null<Int>;
	var touchItem:PsychUIDropDownItem;
	var touchStartX:Float;
	var touchStartY:Float;
	var touchLastY:Float;
	var touchRemainder:Float;
	var touchMoved:Bool;
	#end

	public function new(x:Float, y:Float, list:Array<String>, callback:Int->String->Void, ?width:Float = 100)
	{
		super(x, y);
		if (list == null)
			list = [];

		setGraphicSize(width, 20);
		updateHitbox();
		textObj.y += 2;

		button = new FlxSprite(behindText.width + 1, 0).loadGraphic(Paths.image('psych-ui/dropdown_button', 'embed'), true, 20, 20);
		button.animation.add('normal', [0], false);
		button.animation.add('pressed', [1], false);
		button.animation.play('normal', true);
		add(button);

		onSelect = callback;

		onChange = function(old:String, cur:String)
		{
			if (old != cur)
			{
				_curFilter = list.filter(function(str:String) return str.startsWith(cur));
				showDropDown(true, 0, _curFilter);
			}
		}
		unfocus = function()
		{
			showDropDownClickFix();
			showDropDown(false);
		}

		for (option in list)
			addOption(option);

		selectedIndex = 0;
		showDropDown(false);
	}

	function set_selectedIndex(v:Int)
	{
		selectedIndex = v;
		if (selectedIndex < 0 || selectedIndex >= list.length)
			selectedIndex = -1;

		@:bypassAccessor selectedLabel = list[selectedIndex];
		text = (selectedLabel != null) ? selectedLabel : '';
		return selectedIndex;
	}

	function set_selectedLabel(v:String)
	{
		var id:Int = list.indexOf(v);
		if (id >= 0)
		{
			@:bypassAccessor selectedIndex = id;
			selectedLabel = v;
			text = selectedLabel;
		}
		else
		{
			@:bypassAccessor selectedIndex = -1;
			selectedLabel = null;
			text = '';
		}
		return selectedLabel;
	}

	var _items:Array<PsychUIDropDownItem> = [];

	public var curScroll:Int = 0;

	override function update(elapsed:Float)
	{
		var lastFocus = PsychUIInputText.focusOn;
		#if FLX_TOUCH
		if (lastFocus == this && handleTouchScroll())
			return;
		#end
		super.update(elapsed);
		if (FlxG.mouse.justPressed)
		{
			if (FlxG.mouse.overlaps(button, camera))
			{
				button.animation.play('pressed', true);
				if (lastFocus != this)
					PsychUIInputText.focusOn = this;
				else if (PsychUIInputText.focusOn == this)
					PsychUIInputText.focusOn = null;
			}
		}
		else if (FlxG.mouse.released && button.animation.curAnim != null && button.animation.curAnim.name != 'normal')
			button.animation.play('normal', true);

		if (lastFocus != PsychUIInputText.focusOn)
		{
			showDropDown(PsychUIInputText.focusOn == this);
		}
		else if (PsychUIInputText.focusOn == this)
		{
			var wheel:Int = FlxG.mouse.wheel;
			if (FlxG.keys.justPressed.UP)
				wheel++;
			if (FlxG.keys.justPressed.DOWN)
				wheel--;
			if (wheel != 0)
				scrollBy(-wheel);
		}
	}

	private function showDropDownClickFix()
	{
		#if FLX_TOUCH
		if (touchId != null)
			return;
		#end
		if (FlxG.mouse.justPressed)
		{
			for (item in _items) // extra update to fix a little bug where it wouldnt click on any option if another input text was behind the drop down
				if (item != null && item.active && item.visible)
					item.update(0);
		}
	}

	#if FLX_TOUCH
	function handleTouchScroll():Bool
	{
		if (touchId == null)
		{
			for (touch in FlxG.touches.list)
			{
				if (!touch.justPressed)
					continue;
				final item = itemAtTouch(touch);
				if (item == null)
					continue;
				touchId = touch.touchPointID;
				touchItem = item;
				touchStartX = touch.x;
				touchStartY = touchLastY = touch.y;
				touchRemainder = 0;
				touchMoved = false;
				return true;
			}
			return false;
		}

		final touch = FlxG.touches.getByID(touchId);
		if (touch == null)
		{
			resetTouchScroll();
			return false;
		}
		touchRemainder += touch.y - touchLastY;
		touchLastY = touch.y;
		touchMoved = touchMoved || Math.abs(touch.x - touchStartX) >= TouchStep || Math.abs(touch.y - touchStartY) >= TouchStep;
		final steps = Std.int(touchRemainder / TouchStep);
		if (steps != 0)
		{
			touchRemainder -= steps * TouchStep;
			scrollBy(-steps);
		}
		if (touch.justReleased || !touch.pressed)
		{
			final item = touchItem;
			final select = touch.justReleased && !touchMoved && item == itemAtTouch(touch);
			resetTouchScroll();
			if (select && item != null && item.onClick != null)
			{
				item.onClick();
				if (PsychUIInputText.focusOn == this)
					PsychUIInputText.focusOn = null;
			}
		}
		return true;
	}

	function itemAtTouch(touch:FlxTouch):PsychUIDropDownItem
	{
		for (item in _items)
			if (item.active && item.visible && touch.overlaps(item.bg, camera))
				return item;
		return null;
	}

	function resetTouchScroll():Void
	{
		touchId = null;
		touchItem = null;
	}
	#end

	function scrollBy(steps:Int):Void
	{
		final next = clampScroll(curScroll + steps, _curFilter);
		if (next != curScroll)
			showDropDown(true, next, _curFilter);
	}

	function clampScroll(scroll:Int, onlyAllowed:Array<String>):Int
	{
		final count = onlyAllowed != null ? onlyAllowed.length : list.length;
		return Std.int(Math.max(0, Math.min(count - 1, scroll)));
	}

	public function showDropDown(vis:Bool = true, scroll:Int = 0, onlyAllowed:Array<String> = null)
	{
		if (!vis)
		{
			text = selectedLabel;
			_curFilter = null;
			#if FLX_TOUCH
			resetTouchScroll();
			#end
		}

		curScroll = clampScroll(scroll, onlyAllowed);
		if (vis)
		{
			var n:Int = 0;
			var txtY:Float = behindText.y + behindText.height + 1;
			for (item in _items)
			{
				final eligible = onlyAllowed == null || onlyAllowed.contains(item.label);
				final wasVisible = item.visible;
				item.active = item.visible = eligible && n++ >= curScroll;
				if (!item.visible)
					continue;
				if (!wasVisible || item.y != txtY)
				{
					item.y = txtY;
					item.forceNextUpdate = true;
				}
				txtY += item.height;
			}
			bg.scale.y = txtY - behindText.y + 2;
			bg.updateHitbox();
		}
		else
		{
			for (item in _items)
				item.active = item.visible = false;

			bg.scale.y = 20;
			bg.updateHitbox();
		}
	}

	public var broadcastDropDownEvent:Bool = true;

	function clickedOn(num:Int, label:String)
	{
		selectedIndex = num;
		showDropDown(false);
		if (onSelect != null)
			onSelect(num, label);
		if (broadcastDropDownEvent)
			PsychUIEventHandler.event(CLICK_EVENT, this);
	}

	function addOption(option:String)
	{
		@:bypassAccessor list.push(option);
		var curID:Int = list.length - 1;
		var item:PsychUIDropDownItem = cast recycle(PsychUIDropDownItem);
		item.x = 1;
		item.y = 1;
		item.label = option;
		item.visible = item.active = false;
		item.onClick = function() clickedOn(curID, option);
		item.forceNextUpdate = true;
		_items.push(item);
		insert(1, item);
	}

	function set_list(v:Array<String>)
	{
		var selected:String = selectedLabel;
		showDropDown(false);

		for (item in _items)
			item.kill();

		_items = [];
		list = [];
		for (option in v)
			addOption(option);

		if (selectedLabel != null)
			selectedLabel = selected;
		return v;
	}
}

class PsychUIDropDownItem extends FlxSpriteGroup
{
	public var hoverStyle:UIStyleData = {
		bgColor: 0xFF0066FF,
		textColor: FlxColor.WHITE,
		bgAlpha: 1
	};
	public var normalStyle:UIStyleData = {
		bgColor: FlxColor.WHITE,
		textColor: FlxColor.BLACK,
		bgAlpha: 1
	};

	public var bg:FlxSprite;
	public var text:FlxText;

	public function new(x:Float = 0, y:Float = 0, width:Int = 100)
	{
		super(x, y);

		bg = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
		bg.setGraphicSize(width, 20);
		bg.updateHitbox();
		add(bg);

		text = new FlxText(0, 0, width, 8);
		text.color = FlxColor.BLACK;
		add(text);
	}

	public var onClick:Void->Void;
	public var forceNextUpdate:Bool = false;

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if (FlxG.mouse.justMoved || FlxG.mouse.justPressed || forceNextUpdate)
		{
			var overlapped:Bool = (FlxG.mouse.overlaps(bg, camera));

			var style = overlapped ? hoverStyle : normalStyle;
			bg.color = style.bgColor;
			text.color = style.textColor;
			bg.alpha = style.bgAlpha;
			forceNextUpdate = false;

			if (overlapped && FlxG.mouse.justPressed)
				onClick();
		}

		text.x = bg.x;
		text.y = bg.y + bg.height / 2 - text.height / 2;
	}

	public var label(default, set):String;

	function set_label(v:String)
	{
		label = v;
		text.text = v;
		bg.scale.y = text.height + 6;
		bg.updateHitbox();
		return v;
	}
}
