using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using Godot.Collections;
using TruelyInteractive.Checks;

namespace TruelyInteractive.LocalePicker;

/// <summary>Full API test of LocalePicker and LocaleDialog: every method, property, signal and theme item. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private readonly List<Translation> _translations = [];

    protected override Task RunTests()
    {
        AddProjectLocales();
        TestLists();
        TestLocale();
        TestSignals();
        TestFilter();
        TestProjectLocalesOnly();
        TestNativeNames();
        TestNamesFollowTranslation();
        TestFocus();
        TestTheme();
        TestDialog();
        RemoveProjectLocales();
        return Task.CompletedTask;
    }

    private void AddProjectLocales()
    {
        foreach (string locale in new string[] { "fr", "ja", "de_DE", "de_AT" })
        {
            var translation = new Translation();
            translation.Locale = locale;
            TranslationServer.AddTranslation(translation);
            _translations.Add(translation);
        }
    }

    private void RemoveProjectLocales()
    {
        foreach (Translation translation in _translations)
        {
            TranslationServer.RemoveTranslation(translation);
        }
    }

    private static Array<Node> Lists(Godot.LocalePicker picker)
    {
        return picker.FindChildren("*", "ItemList", true, false);
    }

    private Godot.LocalePicker NewPicker()
    {
        var picker = new Godot.LocalePicker();
        AddChild(picker);
        return picker;
    }

    private void TestLists()
    {
        var picker = NewPicker();
        ExpectEqual(picker.ProjectLocalesOnly, false, "ProjectLocalesOnly is off by default");
        ExpectEqual(picker.Locale, "", "nothing is picked at first");
        Expect(System.Array.IndexOf(picker.GetLanguageCodes(), "de") >= 0, "the language list has de");
        Expect(System.Array.IndexOf(picker.GetLanguageCodes(), "fr") >= 0, "the language list has fr");
        ExpectEqual(picker.GetCountryCodes()[0], "", "the first country entry is the language alone");
        Expect(System.Array.IndexOf(picker.GetCountryCodes(), "AT") >= 0, "the country list has AT");
        picker.Refresh();
        Expect(System.Array.IndexOf(picker.GetLanguageCodes(), "de") >= 0, "Refresh keeps the lists");
        picker.QueueFree();
    }

    private void TestLocale()
    {
        var picker = NewPicker();
        picker.Locale = "de-AT";
        ExpectEqual(picker.GetLanguage(), "de", "GetLanguage");
        ExpectEqual(picker.GetCountry(), "AT", "GetCountry");
        ExpectEqual(picker.Locale, "de_AT", "Locale is standardized");
        picker.Locale = "fr";
        ExpectEqual(picker.GetCountry(), "", "a locale without country picks the language alone");
        picker.Locale = "";
        ExpectEqual(picker.GetLanguage(), "", "an empty locale picks nothing");
        picker.QueueFree();
    }

    private void TestSignals()
    {
        var picker = NewPicker();
        var selected = new List<string>();
        var activated = new List<string>();
        picker.LocaleSelected += locale => selected.Add(locale);
        picker.LocaleActivated += locale => activated.Add(locale);
        picker.Locale = "ja";
        ExpectEqual(selected.Count, 0, "setting Locale from code emits nothing");
        var lists = Lists(picker);
        ((ItemList)lists[0]).EmitSignal(ItemList.SignalName.ItemSelected, System.Array.IndexOf(picker.GetLanguageCodes(), "fr"));
        ExpectEqual(string.Join(",", selected), "fr", "selecting a language emits LocaleSelected");
        ((ItemList)lists[1]).EmitSignal(ItemList.SignalName.ItemSelected, System.Array.IndexOf(picker.GetCountryCodes(), "CA"));
        ExpectEqual(string.Join(",", selected), "fr,fr_CA", "selecting a country emits LocaleSelected");
        ((ItemList)lists[0]).EmitSignal(ItemList.SignalName.ItemActivated, 0);
        ExpectEqual(string.Join(",", activated), "fr_CA", "activating an entry emits LocaleActivated");
        ExpectEqual(picker.Locale, "fr_CA", "Locale holds the pick");
        picker.QueueFree();
    }

    private void TestFilter()
    {
        var picker = NewPicker();
        picker.FilterText = "fren";
        ExpectEqual(picker.FilterText, "fren", "FilterText");
        Expect(System.Array.IndexOf(picker.GetLanguageCodes(), "fr") >= 0, "the filter keeps French");
        Expect(System.Array.IndexOf(picker.GetLanguageCodes(), "de") < 0, "the filter drops German");
        Expect(System.Array.IndexOf(picker.GetCountryCodes(), "AT") < 0, "the filter drops Austria");
        picker.FilterText = "";
        Expect(System.Array.IndexOf(picker.GetLanguageCodes(), "de") >= 0, "an empty filter lists all");
        picker.QueueFree();
    }

    private void TestProjectLocalesOnly()
    {
        var picker = NewPicker();
        picker.ProjectLocalesOnly = true;
        Expect(System.Array.IndexOf(picker.GetLanguageCodes(), "fr") >= 0, "the project has fr");
        Expect(System.Array.IndexOf(picker.GetLanguageCodes(), "ja") >= 0, "the project has ja");
        Expect(System.Array.IndexOf(picker.GetLanguageCodes(), "zu") < 0, "the project has no zu");
        picker.Locale = "de_DE";
        Expect(System.Array.IndexOf(picker.GetCountryCodes(), "AT") >= 0, "German has Austria");
        Expect(System.Array.IndexOf(picker.GetCountryCodes(), "FR") < 0, "German has no France");
        Expect(System.Array.IndexOf(picker.GetCountryCodes(), "") < 0, "German has no entry without a country");
        picker.Locale = "fr";
        ExpectEqual(string.Join(",", picker.GetCountryCodes()), "", "French has the language alone");
        ExpectEqual(picker.GetCountryCodes().Length, 1, "French has one country entry");
        picker.ProjectLocalesOnly = false;
        Expect(System.Array.IndexOf(picker.GetLanguageCodes(), "zu") >= 0, "unlimited lists zu again");
        picker.QueueFree();
    }

    private void TestNativeNames()
    {
        var picker = NewPicker();
        var list = (ItemList)Lists(picker)[0];
        ExpectEqual(picker.ShowNativeNames, true, "ShowNativeNames is on by default");
        ExpectEqual(list.GetItemText(System.Array.IndexOf(picker.GetLanguageCodes(), "de")), LocaleOptionButton.GetNativeName("de"), "languages show their native name");
        picker.FilterText = "german";
        Expect(System.Array.IndexOf(picker.GetLanguageCodes(), "de") >= 0, "the filter finds a language by its English name");
        picker.FilterText = "";
        picker.ShowNativeNames = false;
        ExpectEqual(list.GetItemText(System.Array.IndexOf(picker.GetLanguageCodes(), "de")), TranslationServer.GetLanguageName("de"), "English names without ShowNativeNames");
        picker.QueueFree();
    }

    private void TestNamesFollowTranslation()
    {
        var picker = NewPicker();
        picker.ShowNativeNames = false;
        var list = (ItemList)Lists(picker)[0];
        string before = list.GetItemText(System.Array.IndexOf(picker.GetLanguageCodes(), "fr"));
        var translation = new Translation();
        translation.Locale = "xx";
        translation.AddMessage(before, "Frenchish");
        TranslationServer.AddTranslation(translation);
        string original = TranslationServer.GetLocale();
        TranslationServer.SetLocale("xx");
        string after = list.GetItemText(System.Array.IndexOf(picker.GetLanguageCodes(), "fr"));
        ExpectEqual(after, "Frenchish", "names use the translations of the project");
        TranslationServer.SetLocale(original);
        TranslationServer.RemoveTranslation(translation);
        ExpectEqual(TranslationServer.GetLocale(), original, "the picker does not change the language");
        picker.QueueFree();
    }

    private void TestFocus()
    {
        var picker = NewPicker();
        var lists = Lists(picker);
        var languages = (ItemList)lists[0];
        var countries = (ItemList)lists[1];
        Expect(languages.FocusMode != Control.FocusModeEnum.None, "the language list takes focus");
        Expect(countries.FocusMode != Control.FocusModeEnum.None, "the country list takes focus");
        Expect(languages.GetNode(languages.FocusNeighborRight) == countries, "right of the languages is the countries");
        Expect(countries.GetNode(countries.FocusNeighborLeft) == languages, "left of the countries is the languages");
        picker.FocusLanguageList();
        Expect(languages.HasFocus(), "FocusLanguageList focuses the language list");
        picker.QueueFree();
    }

    private void TestTheme()
    {
        var picker = NewPicker();
        Expect(picker.HasThemeConstant("list_separation"), "theme constant list_separation exists");
        picker.AddThemeConstantOverride("list_separation", 20);
        ExpectEqual(picker.GetThemeConstant("list_separation"), 20, "list_separation can be overridden");
        picker.QueueFree();
    }

    private void TestDialog()
    {
        var dialog = new Godot.LocaleDialog();
        AddChild(dialog);
        var picked = new List<string>();
        dialog.LocaleSelected += locale => picked.Add(locale);
        Expect(dialog.GetPicker() is Godot.LocalePicker, "GetPicker returns the picker");
        Expect(dialog.GetOkButton().Disabled, "OK is disabled without a pick");
        dialog.ProjectLocalesOnly = true;
        ExpectEqual(dialog.GetPicker().ProjectLocalesOnly, true, "ProjectLocalesOnly is forwarded");
        ExpectEqual(dialog.ShowNativeNames, true, "ShowNativeNames is on by default");
        dialog.ShowNativeNames = false;
        ExpectEqual(dialog.GetPicker().ShowNativeNames, false, "ShowNativeNames is forwarded");
        dialog.Locale = "fr";
        ExpectEqual(dialog.Locale, "fr", "Locale is forwarded");
        Expect(!dialog.GetOkButton().Disabled, "OK is enabled with a pick");
        dialog.GetOkButton().EmitSignal(BaseButton.SignalName.Pressed);
        ExpectEqual(string.Join(",", picked), "fr", "OK emits LocaleSelected");
        dialog.PopupLocaleDialog();
        Expect(dialog.Visible, "PopupLocaleDialog opens the dialog");
        dialog.Hide();
        dialog.QueueFree();
    }
}
