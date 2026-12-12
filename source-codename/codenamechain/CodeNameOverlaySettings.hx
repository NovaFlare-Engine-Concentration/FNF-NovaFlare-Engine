package codenamechain;

import Main as NovaFlareMain;
import general.backend.ClientPrefs;
import general.objects.screen.MouseEffect;
import openfl.Lib;
import codename.funkin.options.Options;

import flixel.FlxG;

/** Keeps the CNE Extra Setting and NovaFlare-owned overlay in sync. */
class CodeNameOverlaySettings
{
	public static function applyWatermarkScale(value:Float, persist:Bool = true):Void
	{
		value = Math.max(0, Math.min(5, value));
		ClientPrefs.data.watermarkScale = value;

		if (NovaFlareMain.watermark != null) {
			NovaFlareMain.watermark.scaleX = NovaFlareMain.watermark.scaleY = value;
			NovaFlareMain.watermark.y = Lib.current.stage.stageHeight - 5
				- NovaFlareMain.watermark.scaleY * NovaFlareMain.watermark.bitmapData.height;
		}

		if (persist) ClientPrefs.saveSettings();
	}

	public static function applyMouseEffects(value:Bool):Void
	{
		MouseEffect.setUserEffectsEnabled(value);
	}

	public static function applyUpdateLimit(value:Int):Void
	{
		value = Std.int(Math.max(24, Math.min(1000, value)));
		ClientPrefs.data.framerate = value;
		FlxG.updateFramerate = value;
		ClientPrefs.saveSettings();
	}

	public static function applyDrawLimit(value:Int):Void
	{
		value = Std.int(Math.max(24, Math.min(2000, value)));
		ClientPrefs.data.drawFramerate = value;
		general.backend.RenderResolution.applyDrawRate(FlxG.stage);
		ClientPrefs.saveSettings();
	}

	public static function applyStableUpdatePacing(value:Bool):Void
	{
		ClientPrefs.data.stableUpdatePacing = value;
		ClientPrefs.applyStableUpdatePacingPreference();
		ClientPrefs.saveSettings();
	}

	public static function applyIndependentDraw(value:Bool):Void
	{
		ClientPrefs.data.lockRender = value;
		general.backend.RenderResolution.applyDrawRate(FlxG.stage);
		ClientPrefs.saveSettings();
	}

	public static function applyIndependentRender(value:Bool):Void
	{
		ClientPrefs.data.renderThread = value;
		lime.graphics.opengl.GL.setMultiThreaded(value);
		ClientPrefs.saveSettings();
	}

	public static function applyVSync(value:Bool):Void
	{
		ClientPrefs.data.vsync = value;
		ClientPrefs.applyVSyncPreference();
		ClientPrefs.saveSettings();
	}

	public static function applyGenerationalGC(value:Bool):Void
	{
		ClientPrefs.data.generationalGC = value;
		#if (cpp && NOVAFLARE_GC_GENERATIONAL_PREFERENCE && !hxcpp_zgc)
		general.backend.gc.GCManager.configureGenerationalGC(value);
		#end
		ClientPrefs.saveSettings();
	}

	public static function applyAndroidPerformanceHints(value:Bool):Void
	{
		#if android
		ClientPrefs.data.androidPerformanceHints = value;
		mobile.backend.AndroidPerformanceHints.setEnabled(value);
		ClientPrefs.saveSettings();
		#end
	}

	public static function applyAllPerformanceSettings():Void
	{
		ClientPrefs.data.framerate = Options.framerate;
		#if !ios
		ClientPrefs.data.drawFramerate = Options.drawFramerate;
		#end
		ClientPrefs.data.stableUpdatePacing = Options.stableUpdatePacing;
		ClientPrefs.data.lockRender = Options.lockRender;
		ClientPrefs.data.renderThread = Options.renderThread;
		ClientPrefs.data.vsync = Options.vsync;
		ClientPrefs.data.generationalGC = Options.generationalGC;
		#if android
		ClientPrefs.data.androidPerformanceHints = Options.androidPerformanceHints;
		#end

		FlxG.updateFramerate = Options.framerate;
		general.backend.RenderResolution.applyDrawRate(FlxG.stage);
		ClientPrefs.applyStableUpdatePacingPreference();
		lime.graphics.opengl.GL.setMultiThreaded(Options.renderThread);
		#if cpp
		ClientPrefs.applyVSyncPreference();
		#end
		#if (cpp && NOVAFLARE_GC_GENERATIONAL_PREFERENCE && !hxcpp_zgc)
		general.backend.gc.GCManager.configureGenerationalGC(Options.generationalGC);
		#end
		#if android
		mobile.backend.AndroidPerformanceHints.setEnabled(Options.androidPerformanceHints);
		#end
	}
}
