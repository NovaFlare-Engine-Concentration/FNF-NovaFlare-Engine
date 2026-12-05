package developer.display;

#if (cpp && sys && lime_cffi && !disable_cffi)
import lime.system.CFFI;
#end

#if (cpp && windows)
@:cppFileCode('
#include <windows.h>
#include <thread>
static double nfFrameProcessCpuMs() {
    FILETIME created, exited, kernel, user;
    if (!GetProcessTimes(GetCurrentProcess(), &created, &exited, &kernel, &user)) return -1.0;
    ULARGE_INTEGER kernelTime, userTime;
    kernelTime.LowPart = kernel.dwLowDateTime;
    kernelTime.HighPart = kernel.dwHighDateTime;
    userTime.LowPart = user.dwLowDateTime;
    userTime.HighPart = user.dwHighDateTime;
    return (kernelTime.QuadPart + userTime.QuadPart) / 10000.0;
}
')
#elseif (cpp && (android || linux || mac || ios))
@:cppFileCode('
#include <time.h>
#include <thread>
static double nfFrameProcessCpuMs() {
#ifdef CLOCK_PROCESS_CPUTIME_ID
    timespec time;
    if (clock_gettime(CLOCK_PROCESS_CPUTIME_ID, &time) == 0)
        return time.tv_sec * 1000.0 + time.tv_nsec / 1000000.0;
#endif
    return -1.0;
}
')
#end
class PerformanceUsage
{
    static inline var SampleIntervalMs = 500;
    static inline var MaximumFrameGapMs = 1500;

    public var cpu(default, null):Null<Float>;
    public var gpu(default, null):Null<Float>;

    var sampling = false;
    var lastFrameAt = -1.0;
    var sampleStartedAt = -1.0;
    var sampleStartedCpu = -1.0;
    var logicalCpuCount = 0;

    #if (cpp && sys && lime_cffi && !disable_cffi)
    var nativeGpuUsage:Bool->Float;
    var lookedUpGpuUsage = false;
    #end

    public function new() {}

    public function refresh(enabled:Bool, stamp:Float):Void
    {
        if (sampling || enabled) gpu = readGpuUsage(enabled);
        sampling = enabled;
        if (!enabled || stamp - lastFrameAt > MaximumFrameGapMs) resetCpu();
    }

    public function recordFrame(stamp:Float):Void
    {
        if (!sampling) return;
        if (stamp < lastFrameAt || stamp - lastFrameAt > MaximumFrameGapMs) resetCpu();
        lastFrameAt = stamp;

        final elapsed = stamp - sampleStartedAt;
        if (sampleStartedAt >= 0 && elapsed < SampleIntervalMs) return;

        final processCpu = processCpuMs();
        if (logicalCpuCount == 0) logicalCpuCount = getLogicalCpuCount();
        // The process clock sums CPU time across threads. Capacity covers the same
        // frame interval across all logical CPUs reported by the host.
        cpu = sampleStartedAt < 0 || sampleStartedCpu < 0
            ? null
            : budgetPercent(processCpu - sampleStartedCpu, elapsed * logicalCpuCount);
        sampleStartedAt = stamp;
        sampleStartedCpu = processCpu;
    }

    function resetCpu():Void
    {
        lastFrameAt = -1;
        sampleStartedAt = -1;
        sampleStartedCpu = -1;
        cpu = null;
    }

    static function budgetPercent(work:Float, elapsed:Float):Null<Float>
    {
        if (!Math.isFinite(work) || !Math.isFinite(elapsed) || work < 0 || elapsed <= 0) return null;
        return Math.min(100, 100 * work / elapsed);
    }

    static function getLogicalCpuCount():Int
    {
        #if (cpp && (windows || android || linux || mac || ios))
        final count:Int = untyped __cpp__('static_cast<int>(std::thread::hardware_concurrency())');
        return count > 0 ? count : 1;
        #else
        return 1;
        #end
    }

    static function processCpuMs():Float
    {
        #if (cpp && (windows || android || linux || mac || ios))
        return untyped __cpp__('nfFrameProcessCpuMs()');
        #else
        return -1;
        #end
    }

    function readGpuUsage(enabled:Bool):Null<Float>
    {
        #if (cpp && sys && lime_cffi && !disable_cffi)
        if (!lookedUpGpuUsage && enabled && CFFI.enabled)
        {
            lookedUpGpuUsage = true;
            try nativeGpuUsage = CFFI.load("lime", "lime_novaflare_gpu_usage", 1)
            catch (error:haxe.Exception) lime.utils.Log.warn('GPU frame timing unavailable: ${error.message}');
        }
        if (nativeGpuUsage != null)
        {
            final percent = nativeGpuUsage(enabled);
            if (enabled && Math.isFinite(percent) && percent >= 0) return Math.min(100, percent);
        }
        #end
        return null;
    }
}
