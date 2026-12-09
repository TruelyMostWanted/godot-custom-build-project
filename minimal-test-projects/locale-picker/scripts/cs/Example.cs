using Godot;

namespace TruelyInteractive.LocalePicker;

/// <summary>Minimal example of Locale Picker: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // Show the picker and read the choice
        var picker = new Godot.LocalePicker();
        picker.Locale = "de_AT";
        picker.LocaleSelected += locale => GD.Print("Selected: ", locale);
        picker.LocaleActivated += locale => GD.Print("Activated: ", locale);
        AddChild(picker);
        GD.Print("Picked: ", picker.Locale);
        GD.Print("Language: ", picker.GetLanguage(), ", country: ", picker.GetCountry());

        // Limit the picker to the locales of the project
        var translation = new Translation();
        translation.Locale = "fr";
        TranslationServer.AddTranslation(translation);
        picker.ProjectLocalesOnly = true;
        GD.Print("Languages of the project: ", string.Join(",", picker.GetLanguageCodes()));

        // Filter the lists
        picker.ProjectLocalesOnly = false;
        picker.FilterText = "ger";
        GD.Print("Filtered languages: ", string.Join(",", picker.GetLanguageCodes()));
        picker.FilterText = "";

        // Pick a locale in a dialog
        var dialog = new Godot.LocaleDialog();
        dialog.ProjectLocalesOnly = true;
        dialog.LocaleSelected += locale => TranslationServer.SetLocale(locale);
        AddChild(dialog);
        dialog.Locale = TranslationServer.GetLocale();
        dialog.PopupLocaleDialog();
        dialog.GetPicker().Locale = "fr";
        dialog.GetOkButton().EmitSignal(BaseButton.SignalName.Pressed);
        GD.Print("Language of the game: ", TranslationServer.GetLocale());

        // Give the picker the focus (keyboard and gamepad)
        picker.FocusLanguageList();
        GD.Print("Focus is on the language list.");
        TranslationServer.RemoveTranslation(translation);
        GetTree().Quit();
    }
}
