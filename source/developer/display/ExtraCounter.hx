package developer.display;

import developer.console.Console;

class ExtraCounter extends Sprite
{
	public var typeName:TextField;
	public var typeData:TextField;

	public var bgSprite:FPSBG;

	public var graphMonitor:GraphMonitor;
	final usageReadout:UsageReadout;

	public function new(x:Float = 10, y:Float = 10)
	{
		super();

		this.x = x;
		this.y = y;

		bgSprite = new FPSBG(320, 75, 10, 0.3);
		addChild(bgSprite);

		this.typeName = new TextField();
		this.typeData = new TextField();
		
		for (label in [this.typeData, this.typeName])
		{
			label.x = 0;
			label.y = 0;
			label.defaultTextFormat = new TextFormat(Assets.getFont("assets/fonts/FPS.ttf").fontName, 18, 0xFFFFFFFF, false, null, null, RIGHT, 0, 0);
			label.wordWrap = false;
			label.selectable = false;
			label.mouseEnabled = false;
			addChild(label);
		}

		usageReadout = new UsageReadout(bgSprite.width, 19);
		usageReadout.y = 72;
		addChild(usageReadout);

		graphMonitor = new GraphMonitor(0, 0, 350, 232);
		graphMonitor.setBackground(FlxColor.fromRGB(100, 100, 100, 255), 0.3);
		graphMonitor.maxHistory = 40;

		graphMonitor.setSmoothCurve(false);
		graphMonitor.graphLineThickness = 2;
		graphMonitor.graphFillAlpha = 0.2;
		graphMonitor.graphLineAlpha = 1.0;
		graphMonitor.tabSelectorAlpha = 0.3;

		graphMonitor.addMonitor("Update", "TPS", () -> DataCalc.updateFPS, 0, () -> ClientPrefs.data.framerate, 0xFFFF005D, 0xFF00FF91, "Update Frame");
		graphMonitor.addMonitor("Draw", "FPS", () -> DataCalc.drawFPS, 0, () -> DataCalc.drawRateLimit, 0xFFFF005D, 0xFF00FF91, "Draw Frame");
		graphMonitor.addMonitor("App Mem", "MB", function() return DataCalc.appMem, 0, 4096, 0xFF00FF91, 0xFFFF005D);
		graphMonitor.addMonitor("GC Mem", "MB", function() return DataCalc.gcMem, 0, 1024, 0xFF00FF91, 0xFFFF005D);
		graphMonitor.addMonitor("CPU", "%", () -> DataCalc.cpuUsage, 0, 100)
			.available = () -> DataCalc.cpuUsage != null;
		graphMonitor.addMonitor("GPU", "%", () -> DataCalc.gpuUsage, 0, 100)
			.available = () -> DataCalc.gpuUsage != null;
		addChild(graphMonitor);

		typeName.x -= 10;
		typeData.x += 100;
	}

	public function update(?detailed:Bool):Void
	{
		detailed ??= Console.isAvailable();
		bgSprite.visible = !detailed;
		typeName.visible = !detailed;
		typeData.visible = !detailed;
		graphMonitor.visible = detailed;
		graphMonitor.setRenderingEnabled(detailed);
		if (detailed)
		{
			usageReadout.visible = false;
			return;
		}

		for (label in [this.typeData, this.typeName])
		{
			if (ClientPrefs.data.rainbowFPS)
			{
				label.textColor = ColorReturn.transfer(DataCalc.drawFPS, DataCalc.drawRateLimit);
			}
			else
			{
				label.textColor = 0xFFFFFFFF;
			}

			if (!ClientPrefs.data.rainbowFPS && DataCalc.drawFPS <= DataCalc.drawRateLimit / 2)
			{
				label.textColor = 0xFFFF0000;
			}
		}

		usageReadout.update(DataCalc.cpuUsage, DataCalc.gpuUsage);
		this.typeName.text = "Update \nDraw \nMemory \n";
		bgSprite.scaleY = usageReadout.visible ? 99 / 75 : 1.0;

		var outputText:String = '';
		var showTime:Float = Math.floor((DataCalc.updateFrameTime) * 100) / 100;
		outputText += DataCalc.updateFPS + " / " + ClientPrefs.data.framerate + "tps (" + Display.fix(showTime, 2) + " ms) \n";
		showTime = Math.floor((DataCalc.drawFrameTime) * 100) / 100;
		outputText += DataCalc.drawFPS + " / " + DataCalc.drawRateLimit + "fps (" + Display.fix(showTime, 2) + " ms) \n";
		outputText += "APP:" + FlxMath.roundDecimal(DataCalc.appMem, 1) + " GC:" + FlxMath.roundDecimal(DataCalc.gcMem, 1) + " MB \n";
		this.typeData.text = outputText;
		typeData.width = typeData.textWidth;
		typeData.x = bgSprite.x + bgSprite.width - typeData.width - 10;

	}
}
