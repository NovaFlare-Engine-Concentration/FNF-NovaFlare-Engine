package developer.display;

#if sys
import sys.thread.Mutex;
import sys.thread.Thread;
#end

class DataCalc
{
	#if sys
	static var perfTraceEnabled:Bool = Sys.getEnv("NOVAGC_PERF_TRACE") != null;
	#else
	static var perfTraceEnabled:Bool = false;
	#end
	static var perfTraceTime:Float = 0;

	static public var updateFPS:Float = 0;
	static public var updateFrameTime:Float = 0;

	static public var appMem:Float = 0;
	static public var gcMem:Float = 0;

	static public var drawFPS:Float = 0;
	static public var drawFrameTime:Float = 0;
	static public var drawRateLimit(get, never):Int;

	static function get_drawRateLimit():Int
	{
		final window = FlxG.stage.window;
		return window.lockRender ? window.drawFrameRate : Std.int(window.frameRate);
	}

	/////////////////////////////////////////

	static public var updateTimeSave:Float = 0;
	static public var updateMember:Float = 0;
	static var updateInitialized:Bool = false;
	static var memoryTargetApp:Float = 0;
	static var memoryTargetGc:Float = 0;
	static var memoryStartApp:Float = 0;
	static var memoryStartGc:Float = 0;
	static var memoryTransitionTime:Float = 0;
	static var memoryInitialized:Bool = false;
	static final usage = new PerformanceUsage();
	static public var cpuUsage(default, null):Null<Float>;
	static public var gpuUsage(default, null):Null<Float>;
	#if sys
	static var memorySampleMutex:Mutex = new Mutex();
	static var memorySampleThread:Thread;
	static var memorySamplePending:Bool = false;
	static var memorySampleReady:Bool = false;
	static var memorySampleApp:Float = 0;
	static var memorySampleGc:Float = 0;
	#end

	static public function update(sampleUsage:Bool = true)
	{
		updateMember++;

		var time = Lib.getTimer();
		var stamp = haxe.Timer.stamp() * 1000;
		if (updateLastStamp > 0)
		{
			var frameDelta = stamp - updateLastStamp;
			if (frameDelta > updateWorstSample)
				updateWorstSample = frameDelta;
		}
		updateLastStamp = stamp;
		// The first update can arrive after asset loading has taken many
		// seconds. Treat it as the clock origin instead of averaging that load
		// time into live TPS for the next several minutes.
		if (!updateInitialized)
		{
			updateInitialized = true;
			updateTimeSave = time;
			updateLowTime = time;
			updateMember = 0;
			requestMemorySample(time);
			return;
		}
		if (time - updateLowTime >= 1000)
		{
			updateWorstFrameTime = updateWorstSample;
			updateLowFPS = updateWorstSample > 0
				? Math.floor(1000 / updateWorstSample + 0.5)
				: updateFPS;
			updateWorstSample = 0;
			updateLowTime = time;
			requestMemorySample(time);
		}
		if (time - updateTimeSave < ClientPrefs.data.fpsRefreshInterval)
			return;

		var updateWait:Float = time - updateTimeSave;
		var currentMember:Float = updateMember;
		var targetFramerate:Int = ClientPrefs.data.framerate;

		updateTimeSave = time;
		updateMember = 0;
		/////////////////// →更新
		// Report the number of actual updates in the panel's sampling window. The previous 90% smoothing
		// hid a 100+ ms stop-the-world hitch behind a still-high number for
		// several seconds, which made the counter visibly disagree with motion.
		updateFrameTime = updateWait / currentMember;

		var newFPS = Math.floor(1000 / updateFrameTime + 0.5);
		if (newFPS > targetFramerate)
			newFPS = targetFramerate;
		
		updateFPS = newFPS;

		/////////////////// →fps计算

		// Flixel keeps reseting this to 60 on focus gained
		//if (FlxG.stage.window.frameRate != ClientPrefs.data.framerate && FlxG.stage.window.frameRate != FlxG.game.focusLostFramerate) {
		//	FlxG.stage.window.frameRate = ClientPrefs.data.framerate;
		//}

		updateMemoryDisplay(time);
		usage.refresh(sampleUsage, lime.system.System.getTimerNano());
		cpuUsage = usage.cpu;
		gpuUsage = usage.gpu;

		if (perfTraceEnabled && time - perfTraceTime >= 1000)
		{
			perfTraceTime = time;
			var wallTimeMs:Float = Date.now().getTime();
			Sys.println('frame:time_ms=${time} update_fps=${updateFPS} draw_fps=${drawFPS} update_low_fps=${updateLowFPS} draw_low_fps=${drawLowFPS} update_ms=${updateFrameTime} draw_ms=${drawFrameTime} update_worst_ms=${updateWorstFrameTime} draw_worst_ms=${drawWorstFrameTime} app_mb=${appMem} gc_mb=${gcMem} wall_time_ms=${wallTimeMs}');
		}

		/////////////////// →memory计算

		////////////////// 数据初始化
	}

	static public function usageText():String
	{
		final cpu = cpuUsage;
		final gpu = gpuUsage;
		final cpuText = cpu == null ? "" : "CPU " + Math.round(cpu) + "%";
		final gpuText = gpu == null ? "" : "GPU " + Math.round(gpu) + "%";
		return cpuText == "" ? gpuText : gpuText == "" ? cpuText : cpuText + "   " + gpuText;
	}

	/**
	 * Heap statistics need a consistent NovaGC region snapshot. Large asset
	 * sets can contain thousands of regions, so taking that snapshot on the
	 * stage/update thread creates a visible one-second hitch. Keep the same
	 * 1 Hz display accuracy, but let one persistent worker take the snapshot
	 * and only publish its completed result from the main thread.
	 */
	static function requestMemorySample(time:Float):Void
	{
		#if sys
		var worker:Thread = null;
		memorySampleMutex.acquire();
		if (!memorySamplePending)
		{
			memorySamplePending = true;
			if (memorySampleThread == null)
				memorySampleThread = Thread.create(memorySampleWorker);
			worker = memorySampleThread;
		}
		memorySampleMutex.release();

		if (worker != null)
			worker.sendMessage(true);
		#else
		setMemoryTarget(getAppMem(), getGcMem(), time);
		#end
	}

	static function updateMemoryDisplay(time:Float):Void
	{
		#if sys
		memorySampleMutex.acquire();
		if (memorySampleReady)
		{
			setMemoryTarget(memorySampleApp, memorySampleGc, time);
			memorySampleReady = false;
		}
		memorySampleMutex.release();
		#end
		if (memoryInitialized)
		{
			var progress = Math.min(1, Math.max(0, (time - memoryTransitionTime) / 1000));
			appMem = memoryStartApp + (memoryTargetApp - memoryStartApp) * progress;
			gcMem = memoryStartGc + (memoryTargetGc - memoryStartGc) * progress;
		}
	}

	static function setMemoryTarget(app:Float, gc:Float, time:Float):Void
	{
		// A panel window as long as the sampling interval can show the latest value directly.
		if (!memoryInitialized || ClientPrefs.data.fpsRefreshInterval >= 1000)
		{
			appMem = app;
			gcMem = gc;
			memoryInitialized = true;
		}
		memoryStartApp = appMem;
		memoryStartGc = gcMem;
		memoryTargetApp = app;
		memoryTargetGc = gc;
		memoryTransitionTime = time;
	}

	#if sys
	static function memorySampleWorker():Void
	{
		while (true)
		{
			Thread.readMessage(true);
			var nextApp = getAppMem();
			var nextGc = getGcMem();

			memorySampleMutex.acquire();
			memorySampleApp = nextApp;
			memorySampleGc = nextGc;
			memorySampleReady = true;
			memorySamplePending = false;
			memorySampleMutex.release();
		}
	}
	#end

	static public var drawTimeSave:Float = 0;
	static public var drawCount:Float = 0;
	static var drawInitialized:Bool = false;

	// Keep the six legacy FPS/memory statics above contiguous. The external
	// first-frame sampler deliberately reads that stable block without calling
	// into the game process. New hitch telemetry lives after the legacy block.
	static public var updateLowFPS:Float = 0;
	static public var updateWorstFrameTime:Float = 0;
	static var updateLastStamp:Float = 0;
	static var updateWorstSample:Float = 0;
	static var updateLowTime:Float = 0;
	static public var drawLowFPS:Float = 0;
	static public var drawWorstFrameTime:Float = 0;
	static var drawLastStamp:Float = 0;
	static var drawWorstSample:Float = 0;
	static var drawLowTime:Float = 0;

	static public function draw()
	{
		var stamp = lime.system.System.getTimerNano();
		usage.recordFrame(stamp);
		if (!drawInitialized || stamp < drawLastStamp)
		{
			drawInitialized = true;
			drawLastStamp = stamp;
			drawTimeSave = stamp;
			drawLowTime = stamp;
			drawCount = 0;
			drawWorstSample = 0;
			return;
		}
		drawCount++;
		var frameDelta = stamp - drawLastStamp;
		if (frameDelta > drawWorstSample)
			drawWorstSample = frameDelta;
		drawLastStamp = stamp;
		if (stamp - drawLowTime >= 1000)
		{
			drawWorstFrameTime = drawWorstSample;
			drawLowFPS = drawWorstSample > 0
				? Math.floor(1000 / drawWorstSample + 0.5)
				: drawFPS;
			drawWorstSample = 0;
			drawLowTime = stamp;
		}
		var drawWait:Float = stamp - drawTimeSave;
		if (drawWait < ClientPrefs.data.fpsRefreshInterval)
			return;

		var currentCount:Float = drawCount;

		drawTimeSave = stamp;
		drawCount = 0;

		/////////////////// →更新
		drawFrameTime = drawWait / currentCount;

		drawFPS = Math.floor(1000 / drawFrameTime + 0.5);

		////////////////////////////// 数据初始化
	}

	static public function getAppMem():Float
	{
		#if hxcpp_zgc
		return FlxMath.roundDecimal(Gc.memInfo64(8) / 1024 / 1024, 2);
		#else
		return FlxMath.roundDecimal(Gc.memInfo64(4) / 1024 / 1024, 2);
		#end
	}

	static function getCommittedGcMem():Float
	{
		return FlxMath.roundDecimal(Gc.memInfo64(4) / 1024 / 1024, 2); //转化为MB
	}

	static public function getGcMem():Float
	{
		return FlxMath.roundDecimal(Gc.memInfo64(2) / 1024 / 1024, 2);
	}

	static function getLargeGcMem():Float
	{
		return FlxMath.roundDecimal(Gc.memInfo64(3) / 1024 / 1024, 2); //转化为MB
	}
}

class Display
{
	static public function fix(data:Float, decimal:Int):String
	{
		var text = Std.string(data);
		var dot = text.indexOf('.');
		return dot == -1
			? StringTools.rpad(text + '.', '0', text.length + decimal + 1)
			: StringTools.rpad(text, '0', dot + decimal + 1);
	}
}

class ColorReturn
{
	static public function transfer(data:Float, maxData:Float):FlxColor
	{
		var red = 0;
		var green = 0;
		var blue = 126;

		if (data < maxData / 2)
		{
			red = 255;
			green = Std.int(255 * data / maxData * 2);
		}
		else
		{
			red = Std.int(255 * (maxData - data) / maxData * 2);
			green = 255;
		}

		return FlxColor.fromRGB(red, green, blue, 255);
	}
}
