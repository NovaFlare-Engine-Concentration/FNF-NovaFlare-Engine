package options.groupData;

class InputGroup extends OptionCata
{
	public function new(X:Float, Y:Float, width:Float, height:Float)
	{
		super(X, Y, width, height);

		var option:Option = new Option(this, 'Input', TITLE);
		addOption(option);

		var option:Option = new Option(this, 'ControlsSubState', STATE);
		option.onChange = function() { changeState(3); };
		addOption(option);
		
		/////--TouchMain--\\\\\
		
		var option:Option = new Option(this, 'TouchMain', TEXT);
		addOption(option);

		var option:Option = new Option(this, 'needMobileControl', BOOL);
		addOption(option);

		var option:Option = new Option(this, 'controlsAlpha', FLOAT, [0, 1, 1]);
		addOption(option);

		var option:Option = new Option(this, 'chartEditorPadSize', INT, [64, 120, 'px']);
		addOption(option);

		#if (mobile && FLX_MOUSE)
		var option:Option = new Option(this, 'PointerLayout', STATE);
		option.setLanguageOverride('Pointer Layout', 'Edit virtual controls');
		option.onChange = mobile.input.VirtualPointerOverlay.openLayoutSettings;
		addOption(option);
		#end
		
		/////--TouchGame--\\\\\

		var option:Option = new Option(this, 'TouchGame', TEXT);
		addOption(option);

		var option:Option = new Option(this, 'MobileControlSelectSubState', STATE);
		option.onChange = function() { changeState(4); };
		addOption(option);

		var option:Option = new Option(this, 'dynamicColors', BOOL);
		addOption(option);

		var option:Option = new Option(this, 'playControlsAlpha', FLOAT, [0, 1, 1]);
		addOption(option);

		var option:Option = new Option(this, 'extraKey', INT, [0, 4]);
		addOption(option);

		var hitboxLocationArray:Array<String> = ['Bottom', 'Top', 'Middle'];
		var option:Option = new Option(this, 'hitboxLocation', STRING, hitboxLocationArray);
		addOption(option);

		var option:Option = new Option(this, 'MobileExtraControl', STATE, 'MobileExtraControl');
		option.onChange = function() { changeState(5); };
		addOption(option);

		changeHeight(0); //初始化真正的height
	}

	function changeState(type:Int) {
		OptionsState.instance.moveState(type);
	}
}
