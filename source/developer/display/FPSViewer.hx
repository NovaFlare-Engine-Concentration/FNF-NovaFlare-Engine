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

import developer.console.Console;
import developer.console.ConsoleTheme.ConsoleMode;
import openfl.events.Event;

class FPSViewer extends Sprite
{
	static inline final GRAPH_INTERVAL_MS = 100;
	var lastGraphStamp:Float = -1;
	var activeConsoleMode:ConsoleMode = NovaFlare;
	var autoExpandEnabled:Bool = false;
	var autoExpanded:Bool = false;

	public function new(x:Float = 10, y:Float = 10)
	{
		super();

		this.x = x;
		this.y = y;

		create();

		scaleX = scaleY = ClientPrefs.data.fpsScale;
		visible = ClientPrefs.data.showFPS;
		refreshPresentation(Console.isAvailable());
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

		extraShow.visible = false;
		extraShow.graphMonitor.visible = false;
		extraShow.graphMonitor.setInputEnabled(false);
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
		final detailed = Console.isAvailable();
		refreshPresentation(detailed);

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
				autoExpanded = false;
				applyPresentation(detailed);
			}
		}

		if (!visible) return;
		if (DataCalc.updateMember == 0)
		{
			if (isHiding)
				fpsShow.update();
			else
				extraShow.update(detailed);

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

	function refreshPresentation(detailed:Bool):Void
	{
		final mode = Console.mode;
		final shouldAutoExpand = mode != NovaFlare && detailed;
		if (mode != activeConsoleMode || shouldAutoExpand != autoExpandEnabled)
		{
			activeConsoleMode = mode;
			autoExpandEnabled = shouldAutoExpand;
			if (autoExpanded) isHiding = true;
			autoExpanded = shouldAutoExpand && isHiding;
			if (autoExpanded) isHiding = false;
		}
		applyPresentation(detailed);
	}

	function applyPresentation(detailed:Bool):Void
	{
		final expanded = visible && !isHiding;
		final showGraph = expanded && detailed;
		if (extraShow.visible == expanded && fpsShow.visible == isHiding && extraShow.graphMonitor.visible == showGraph) return;

		lastGraphStamp = -1;
		fpsShow.visible = isHiding;
		extraShow.visible = expanded;
		extraShow.graphMonitor.setInputEnabled(showGraph);
		if (expanded)
			extraShow.update(detailed);
		else
		{
			extraShow.graphMonitor.visible = false;
			extraShow.graphMonitor.setRenderingEnabled(false);
			if (visible) fpsShow.update();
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
