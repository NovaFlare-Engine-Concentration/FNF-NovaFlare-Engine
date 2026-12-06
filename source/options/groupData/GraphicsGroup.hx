package options.groupData;

import lime.graphics.opengl.GL;
import general.backend.ImageCompression;
import general.backend.RenderResolution;

#if mobile
import general.shaders.MobileShaderConverter;
#end

class GraphicsGroup extends OptionCata
{
	#if cpp
	private var vsyncOption:Option;
	private var previousVSync:Bool;
	#end

	public function new(X:Float, Y:Float, width:Float, height:Float)
	{
		super(X, Y, width, height);

		var option:Option = new Option(this, 'Graphics', TITLE);
		addOption(option);

		/////--帧率--\\\\\

		var option:Option = new Option(this, 'framerate', INT, [24, 2000, 'TPS']);
		addOption(option);
		option.onChange = onChangeFramerate;

		#if !ios
		var option:Option = new Option(this, 'drawFramerate', INT, [24, 2000, 'FPS']);
		addOption(option);
		option.onChange = onChangeDrawFramerate;
		#end

		ClientPrefs.data.loadThreads = CoolUtil.loadingThreadCount(ClientPrefs.data.loadThreads);
		var option:Option = new Option(this, 'loadThreads', INT, [1, CoolUtil.maxLoadingThreads(), ' Thread']);
		option.onChange = () -> validateLoadingThreads(option);
		addOption(option);

		#if (cpp && (desktop || android))
		var option:Option = new Option(this, 'stableUpdatePacing', BOOL);
		addOption(option);
		option.onChange = ClientPrefs.applyStableUpdatePacingPreference;
		#end

		#if !ios
		var option:Option = new Option(this, 'lockRender', BOOL);
		addOption(option);
		option.onChange = onChangelockRender;
		#end

		var option:Option = new Option(this, 'renderThread', BOOL);
		addOption(option);
		option.onChange = onChangerenderThread;

		#if cpp
		vsyncOption = new Option(this, 'vsync', BOOL);
		addOption(vsyncOption);
		previousVSync = ClientPrefs.data.vsync;
		vsyncOption.onChange = onChangeVSync;
		#end

		#if android
		var option:Option = new Option(this, 'androidPerformanceHints', BOOL);
		addOption(option);
		option.onChange = () -> mobile.backend.AndroidPerformanceHints.setEnabled(ClientPrefs.data.androidPerformanceHints);
		#end

		#if (cpp && NOVAFLARE_GC_GENERATIONAL_PREFERENCE && !hxcpp_zgc)
		var option:Option = new Option(this, 'generationalGC', BOOL);
		addOption(option);
		#end

		/////--画质--\\\\\

		var option:Option = new Option(this, 'lowQuality', BOOL);
		addOption(option);

		var resolutionArray:Array<Array<String>> = resoData();
		var option:Option = new Option(this, 'resolution', STRING, resolutionArray);
		addOption(option);
		option.onChange = onChangeResolution;

		var option:Option = new Option(this, 'gameQuality', INT, [0, 3]);
		addOption(option);

		var option:Option = new Option(this, 'antialiasing', BOOL);
		addOption(option);

		var option:Option = new Option(this, 'flashing', BOOL);
		addOption(option);

		var option:Option = new Option(this, 'shaders', BOOL);
		addOption(option);

		#if mobile
		var option:Option = new Option(this, 'autoShaderConversion', BOOL);
		addOption(option);
		option.onChange = onChangeAutoShaderConversion;
		#end

		var option:Option = new Option(this, 'cacheOnGPU', BOOL);
		addOption(option);


		var thresholdLimit = imageCompressionThresholdLimit();
		ClientPrefs.data.minImageCompressionSize = Std.int(Math.max(0, Math.min(ClientPrefs.data.minImageCompressionSize, thresholdLimit)));
		var option:Option = new Option(this, 'minImageCompressionSize', INT, [0, thresholdLimit, 'px']);
		option.onChange = ImageCompression.refreshPreferences;
		addOption(option);

		final ratio = ClientPrefs.data.imageCompressionRatio;
		ClientPrefs.data.imageCompressionRatio = Math.isFinite(ratio) ? FlxMath.bound(ratio, 0.1, 1) : 1;
		var option:Option = new Option(this, 'imageCompressionRatio', FLOAT, [0.1, 1, 2]);
		option.onChange = ImageCompression.refreshPreferences;
		addOption(option);

		/////--FPScounter--\\\\\

		var option:Option = new Option(this, 'FPScounter', TEXT);
		addOption(option);

		var option:Option = new Option(this, 'showFPS', BOOL);
		option.onChange = () -> changeWatermark();
		addOption(option);

		var option:Option = new Option(this, 'rainbowFPS', BOOL);
		addOption(option);

		var option:Option = new Option(this, 'fpsScale', FLOAT, [0, 5, 1]);
		option.onChange = () -> changeWatermark();
		addOption(option);

		var option:Option = new Option(this, 'fpsDisplayMode', STRING, ['TPS', 'FPS']);
		option.onChange = () -> changeWatermark();
		addOption(option);

		var option:Option = new Option(this, 'fpsRefreshInterval', INT,
			[ClientPrefs.MIN_FPS_REFRESH_INTERVAL_MS, ClientPrefs.MAX_FPS_REFRESH_INTERVAL_MS, 'ms']);
		addOption(option);

		/////--Watermark--\\\\\

		var option:Option = new Option(this, 'Watermark', TEXT);
		addOption(option);

		var option:Option = new Option(this, 'showWatermark', BOOL);
		option.onChange = () -> changeWatermark();
		addOption(option);

		var option:Option = new Option(this, 'watermarkScale', FLOAT, [0, 5, 1]);
		option.onChange = () -> changeWatermark();
		addOption(option);

		changeHeight(0); //初始化真正的height
	}

	function resoData():Array<Array<String>>
	{
		var labels = RenderResolution.choices();
		return [labels, labels];
	}

	function imageCompressionThresholdLimit():Int
	{
		if (ImageCompression.deviceLimit > 0) return ImageCompression.deviceLimit;
		#if FLX_OPENGL_AVAILABLE
		return Std.int(Math.max(0, FlxG.bitmap.maxTextureSize));
		#else
		return 0;
		#end
	}

	function changeWatermark() {
		Main.fpsVar.visible = ClientPrefs.data.showFPS;
		Main.fpsVar.scaleX = Main.fpsVar.scaleY = ClientPrefs.data.fpsScale;
		if (Main.watermark != null)
		{
			Main.watermark.updateLayout();
			Main.watermark.visible = ClientPrefs.data.showWatermark;
		}
	}

	function onChangeFramerate()
	{
		FlxG.updateFramerate = ClientPrefs.data.framerate;
		RenderResolution.applyDrawRate(FlxG.stage);
	}

	function validateLoadingThreads(option:Option):Void
	{
		final threads = CoolUtil.loadingThreadCount(ClientPrefs.data.loadThreads);
		if (threads == ClientPrefs.data.loadThreads) return;
		option.setValue(threads);
		option.refreshNumericDisplay();
	}

	#if !ios
	function onChangeDrawFramerate()
	{
		RenderResolution.applyDrawRate(FlxG.stage);
	}

	function onChangelockRender()
	{
		RenderResolution.applyDrawRate(FlxG.stage);
	}
	#end

	#if cpp
	function onChangeVSync():Void
	{
		if (ClientPrefs.applyVSyncPreference())
		{
			previousVSync = ClientPrefs.data.vsync;
			return;
		}

		vsyncOption.setValue(previousVSync);
		@:privateAccess vsyncOption.boolButton.updateDisplay();
		trace('Could not change VSync mode');
	}
	#end

	function onChangerenderThread()
	{
		GL.setMultiThreaded(ClientPrefs.data.renderThread);
	}

	function onChangeResolution()
	{
		RenderResolution.apply(FlxG.stage);
	}

	#if mobile
	function onChangeAutoShaderConversion()
	{
		MobileShaderConverter.setEnabled(ClientPrefs.data.autoShaderConversion);
	}
	#end
}
