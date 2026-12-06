package mobile.input;

#if (mobile && FLX_MOUSE)
import general.backend.language.Language;

/** Localized text for the virtual pointer and its layout editor. */
class VirtualPointerEditorText
{
    public static function get(key:String, ?args:Array<Dynamic>):String
    {
        // The overlay can be constructed before InitState loads the language groups.
        final fallback = switch (key)
        {
            case "editor": "Edit layout";
            case "controls": "Controls";
            case "select": "Select a control";
            case "size": "Size";
            case "opacity": "Opacity";
            case "remove": "Remove";
            case "reset": "Restore defaults";
            case "cancel": "Cancel";
            case "save": "Save";
            case "add": "Add control";
            case "choose": "Choose a key";
            case "previous": "Previous";
            case "next": "Next";
            case "close": "Close";
            case "empty": "No controls yet";
            case "limit": "You can add up to {1} controls";
            case "saveFailed": "Could not save. Try again.";
            case "layout": "Layout";
            case "move": "Drag a control to move it";
            case "keyboard": "Keyboard";
            case "hideKeys": "Hide keys";
            case "ime": "IME";
            case "sensitivity": "Sensitivity";
            default: key;
        };
        return Language.getPhrase('virtualPointer.$key', fallback, args);
    }

    public static function actionLabel(action:String, fallback:String):String
    {
        final key = switch (action)
        {
            case "left": "leftMouse";
            case "right": "rightMouse";
            case "wheel": "wheel";
            case "back": "back";
            case "copy": "copy";
            case "paste": "paste";
            case "key:up", "key:down", "key:left", "key:right", "key:space",
                "key:enter", "key:backspace", "key:delete", "key:insert",
                "key:home", "key:end", "key:page-up", "key:page-down":
                action.substr(4);
            default: return fallback;
        };
        return Language.getPhrase('virtualPointer.$key', fallback);
    }
}
#end
