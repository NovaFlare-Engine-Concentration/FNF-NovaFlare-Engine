package general.backend;

class RhythmStepDispatch
{
	public static function deliver(previousStep:Int, reachedPosition:Float, catchUp:Bool, emit:(Int, Float, Bool)->Bool):Void
	{
		final reachedStep = Math.floor(reachedPosition);
		final forward = reachedStep > previousStep;
		if (catchUp && forward)
		{
			final first = Std.int(Math.max(1, previousStep + 1));
			for (step in first...reachedStep)
				if (!emit(step, step, true)) return;
		}
		emit(reachedStep, reachedPosition, forward);
	}
}
