package developer.display;

class UsageReadout extends Sprite
{
	final panelWidth:Float;
	final cpuLabel:TextField;
	final gpuLabel:TextField;

	public function new(panelWidth:Float, fontSize:Int)
	{
		super();
		this.panelWidth = panelWidth;
		mouseEnabled = mouseChildren = false;
		cpuLabel = createLabel(fontSize);
		gpuLabel = createLabel(fontSize);
	}

	function createLabel(fontSize:Int):TextField
	{
		final label = new TextField();
		label.defaultTextFormat = new TextFormat(Assets.getFont("assets/fonts/FPS.ttf").fontName,
			fontSize, 0xFFFFFF, false, null, null, null, null, CENTER);
		label.height = fontSize + 8;
		label.selectable = false;
		addChild(label);
		return label;
	}

	public function update(cpu:Null<Float>, gpu:Null<Float>):Void
	{
		visible = cpu != null || gpu != null;
		final labelWidth = cpu != null && gpu != null ? panelWidth / 2 : panelWidth;
		gpuLabel.x = cpu != null ? labelWidth : 0;
		updateLabel(cpuLabel, "CPU", cpu, labelWidth);
		updateLabel(gpuLabel, "GPU", gpu, labelWidth);
	}

	function updateLabel(label:TextField, name:String, usage:Null<Float>, labelWidth:Float):Void
	{
		label.visible = usage != null;
		if (usage == null) return;

		final percent = Math.round(FlxMath.bound(usage, 0, 100));
		final text = '$name $percent%';
		if (label.width != labelWidth) label.width = labelWidth;
		if (label.text != text) label.text = text;
		final color = ColorReturn.transfer(100 - percent, 100).rgb;
		if (label.textColor != color) label.textColor = color;
	}
}
