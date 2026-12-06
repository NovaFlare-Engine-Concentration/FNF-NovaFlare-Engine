package funkin.ui.transition;

import flixel.FlxState;
import funkin.play.PlayState.PlayStateParams;

typedef BaseTransitionParams =
{
  ?shouldStopMusic:Bool,
  ?onConstruct:FlxState->Void,
}

@:keep
class Transition
{
  public static function openPlayState(playStateParams:PlayStateParams, ?transitionParams:BaseTransitionParams, asSubState:Bool = false):Void
  {
    LoadingState.loadPlayState(playStateParams, transitionParams?.shouldStopMusic ?? false, asSubState, transitionParams?.onConstruct);
  }
}
