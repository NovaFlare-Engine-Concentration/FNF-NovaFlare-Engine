package developer.display;

/*
	author: beihu235
	bilibili: https://b23.tv/SnqG443
	github: https://github.com/beihu235
	youtube: https://youtube.com/@beihu235?si=NHnWxcUWPS46EqUt
	discord: @beihu235

	thanks Chiny help me adjust data
	github: https://github.com/dmmchh
 */

import openfl.events.Event;

class FPSViewer extends Sprite
{
	static inline final GRAPH_INTERVAL_MS = 100;
	var lastGraphStamp:Float = -1;

	public function new(x:Float = 10, y:Float = 10)
	{
		super();

		this.x = x;
		this.y = y;

		create();

		scaleX = scaleY = ClientPrefs.data.fpsScale;
		visible = ClientPrefs.data.showFPS;
	}

	public static var fpsShow:FPSCounter;
	public static var extraShow:ExtraCounter;

	public var isHiding = true;

	function create()
	{
		fpsShow = new FPSCounter(10, 10);
		addChild(fpsShow);
		fpsShow.update();

		extraShow = new ExtraCounter(10, 10);
		addChild(extraShow);
		extraShow.update();

		extraShow.visible = false;
		extraShow.graphMonitor.setRenderingEnabled(false);

		addEventListener(Event.ENTER_UPDATE, update);
		addEventListener(Event.ENTER_FRAME, draw);
	}

	public var canPress:Bool = true;
	private var lastToggleStamp:Float = -1;
	
	private function update(e:Event):Void
	{
		// Count the event that actually advances Flixel. Native scheduler wakeups
		// which never reach Stage are deliberately excluded.
		DataCalc.update(visible);

		// Hit-testing allocates a transformed Point and walks the display matrix.
		// Only do it for the single update that actually contains a click instead
		// of doing that work at the full (up to 2000 Hz) update rate.
		if (visible && canPress && FlxG.mouse.justPressed && isPointInFPSCounter())
		{
			var now:Float = haxe.Timer.stamp();
			// ENTER_UPDATE can be dispatched more than once while Flixel still
			// exposes the same justPressed edge at very high scheduler rates. One
			// physical click must create/dispose the graph surface exactly once.
			if (lastToggleStamp < 0 || now - lastToggleStamp >= 0.25)
			{
				lastToggleStamp = now;
				isHiding = !isHiding;
				hide();
			}
		}

		if (!visible) return;
		if (DataCalc.updateMember == 0)
		{
			if (isHiding)
				fpsShow.update();
			else
				extraShow.update();

			this.x = 10 - FlxG.game.x;
			this.y = 10 - FlxG.game.y;
		}
		updateGraph();
	}

	function updateGraph():Void
	{
		if (isHiding || !extraShow.graphMonitor.visible) return;
		final now = Lib.getTimer();
		if (lastGraphStamp >= 0 && now >= lastGraphStamp && now - lastGraphStamp < GRAPH_INTERVAL_MS) return;
		lastGraphStamp = now;
		extraShow.graphMonitor.update();
	}

	private function draw(e:Event)
	{
		// ENTER_FRAME is emitted only for a real OpenFL render pass.
		DataCalc.draw();
	}

	function hide():Void
	{
		lastGraphStamp = -1;
		if (isHiding)
		{
			extraShow.visible = false;
			extraShow.graphMonitor.setInputEnabled(false);
			extraShow.graphMonitor.setRenderingEnabled(false);
			fpsShow.visible = true;
		}
		else
		{
			extraShow.visible = true;
			extraShow.graphMonitor.setInputEnabled(true);
			extraShow.update();
			fpsShow.visible = false;
		}
	}

	private function isPointInFPSCounter():Bool
	{
		var target = isHiding ? fpsShow.bgSprite : extraShow.bgSprite;
		final stage = Lib.current.stage;
		// width/height are local to the bitmap and do not include FPSViewer's
		// fpsScale. Stage-space bounds include the complete parent transform.
		final bounds = target.getBounds(stage);
		return bounds.contains(stage.mouseX, stage.mouseY);
	}
}
