package codename.funkin.options.categories;

class ExtraSettings extends TreeMenuScreen
{
	public function new()
	{
		super('Extra Setting', 'Extra settings for the Codename state chain.');

		add(new NumOption('Watermark Size', 'Changes the NovaFlare watermark size in Codename.',
			0, 5, 0.1, 'watermarkScale', value ->
				codenamechain.CodeNameOverlaySettings.applyWatermarkScale(value)));

		add(new Checkbox('Mouse Effects',
			'Controls pointer trails and click effects outside PlayState.', 'mouseEffects',
			() -> codenamechain.CodeNameOverlaySettings.applyMouseEffects(Options.mouseEffects)));

		#if mobile
		add(new Checkbox('Shader Conversion',
			'Automatically converts desktop OpenFL shaders for OpenGL ES 2.0 and 3.0+.',
			'autoShaderConversion',
			() -> general.shaders.MobileShaderConverter.setEnabled(Options.autoShaderConversion)));
		#end

		add(new Checkbox('Skip Title Video',
			'Skips the NovaFlare startup video when entering Codename.', 'skipTitleVideo'));

		add(new NumOption('Update Limit', 'Maximum gameplay update frequency in TPS.',
			24, 2000, 1, 'framerate', value ->
				codenamechain.CodeNameOverlaySettings.applyUpdateLimit(Std.int(value))));

		#if !ios
		add(new NumOption('Draw Limit', 'Maximum rendering frequency in FPS.',
			24, 2000, 1, 'drawFramerate', value ->
				codenamechain.CodeNameOverlaySettings.applyDrawLimit(Std.int(value))));
		#end

		#if (cpp && (desktop || android))
		add(new Checkbox('Stable Update Pacing',
			'Reduces update cadence jitter for steadier frame timing.', 'stableUpdatePacing',
			() -> codenamechain.CodeNameOverlaySettings.applyStableUpdatePacing(Options.stableUpdatePacing)));
		#end

		#if !ios
		add(new Checkbox('Independent Draw',
			'Allows drawing to run independently from the update loop.', 'lockRender',
			() -> codenamechain.CodeNameOverlaySettings.applyIndependentDraw(Options.lockRender)));
		#end

		add(new Checkbox('Independent Render',
			'Uses Lime/OpenGL rendering work on the render thread.', 'renderThread',
			() -> codenamechain.CodeNameOverlaySettings.applyIndependentRender(Options.renderThread)));

		#if cpp
		add(new Checkbox('VSync',
			'Synchronizes rendering with the display refresh cycle.', 'vsync',
			() -> codenamechain.CodeNameOverlaySettings.applyVSync(Options.vsync)));
		#end

		#if (cpp && NOVAFLARE_GC_GENERATIONAL_PREFERENCE && !hxcpp_zgc)
		add(new Checkbox('Generational GC',
			'Uses NovaGC generational collection to reduce collection pauses.', 'generationalGC',
			() -> codenamechain.CodeNameOverlaySettings.applyGenerationalGC(Options.generationalGC)));
		#end

		#if android
		add(new Checkbox('Android Performance Hints',
			'Sends Android performance hints for sustained gameplay workloads.', 'androidPerformanceHints',
			() -> codenamechain.CodeNameOverlaySettings.applyAndroidPerformanceHints(Options.androidPerformanceHints)));
		#end
	}
}
