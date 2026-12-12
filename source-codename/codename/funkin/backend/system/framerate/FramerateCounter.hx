package codename.funkin.backend.system.framerate;

import openfl.display.Sprite;
import openfl.text.TextField;
import openfl.text.TextFormat;

class FramerateCounter extends Sprite {
	public var fpsNum:TextField;
	public var fpsLabel:TextField;
	public var lastFPS:Float = 0;

	public var tpsNum:TextField;
	public var tpsLabel:TextField;
	public var lastTPS:Float = 0;

	public var tpsSeparator:TextField;

	private var frameCount:Int = 0;
	private var updateCount:Int = 0;

	private var accumulatedTime:Float = openfl.Lib.getTimer();
	private var accumulatedUpdateTime:Float = openfl.Lib.getTimer();

	private final updateInterval:Float = 1 / 15;
	private var lastUpdateTime:Float = 0;
	private var lastTPSUpdateTime:Float = 0;

	public function new() {
		super();

		tpsNum = new TextField();
		tpsLabel = new TextField();
		fpsNum = new TextField();
		fpsLabel = new TextField();
		tpsSeparator = new TextField();

		for(label in [tpsNum, tpsLabel, fpsNum, fpsLabel]) {
			label.autoSize = LEFT;
			label.x = 0;
			label.y = 0;
			if (label == tpsNum) label.text = "0";
			else if (label == tpsLabel) label.text = "TPS";
			else if (label == fpsNum) label.text = "0";
			else label.text = "FPS";
			label.multiline = label.wordWrap = false;
			label.defaultTextFormat = new TextFormat(Framerate.fontName,
				label == tpsNum || label == fpsNum ? 18 : 12, -1);
			label.selectable = false;
			addChild(label);
		}

		tpsLabel.alpha = 0.5;
		tpsNum.alpha = 0.5;

		tpsSeparator.autoSize = LEFT;
		tpsSeparator.text = " / ";
		tpsSeparator.multiline = tpsSeparator.wordWrap = false;
		tpsSeparator.defaultTextFormat = new TextFormat(Framerate.fontName, 12, -1);
		tpsSeparator.selectable = false;
		tpsSeparator.alpha = 0.5;
		addChild(tpsSeparator);

		FlxG.signals.postUpdate.add(onPostUpdate);

		updateLabelPosition();
	}

	public function reload() {
		lastUpdateTime = 0;
		lastTPSUpdateTime = 0;
		accumulatedUpdateTime = openfl.Lib.getTimer();
		updateCount = 0;
	}

	public override function __enterFrame(t:Float) {
		if (alpha <= 0.05) return;

		super.__enterFrame(t);

		frameCount++;

		if ((lastUpdateTime += t / 1000) < updateInterval)
		{
			updateLabelPosition();
			return;
		}

		final timer = openfl.Lib.getTimer();

		final time = timer - accumulatedTime;

		accumulatedTime = timer;

		lastFPS = FlxMath.lerp(lastFPS, time <= 0 ? 0 : (1000 / time * frameCount), 1.0 - Math.pow(0.75, time * 0.06));

		fpsNum.text = Std.string(Math.round(lastFPS));
		lastUpdateTime = frameCount = 0;

		updateLabelPosition();
	}

	private function onPostUpdate():Void
	{
		if (alpha <= 0.05) return;

		updateCount++;

		final timer = openfl.Lib.getTimer();
		final time = timer - accumulatedUpdateTime;
		if (time < updateInterval * 1000) return;

		accumulatedUpdateTime = timer;

		lastTPS = FlxMath.lerp(lastTPS, time <= 0 ? 0 : (1000 / time * updateCount), 1.0 - Math.pow(0.75, time * 0.06));
		tpsNum.text = Std.string(Math.round(lastTPS));
		updateCount = 0;

		updateLabelPosition();
	}

	private inline function updateLabelPosition():Void
	{
		fpsNum.y = 0;
		fpsLabel.x = fpsNum.x + fpsNum.width;
		fpsLabel.y = (fpsNum.y + fpsNum.height) - fpsLabel.height;

		tpsSeparator.x = fpsLabel.x + fpsLabel.width;
		tpsSeparator.y = (fpsNum.y + fpsNum.height) - tpsSeparator.height;

		tpsNum.x = tpsSeparator.x + tpsSeparator.width;
		tpsNum.y = 0;
		tpsLabel.x = tpsNum.x + tpsNum.width;
		tpsLabel.y = (fpsNum.y + fpsNum.height) - tpsLabel.height;
	}
}
