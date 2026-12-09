using System.Threading.Tasks;
using Godot;
using Godot.Collections;
using TruelyInteractive.Checks;

namespace TruelyInteractive.ArrayCapacity;

/// <summary>
/// Full API test of Array Capacity: WithCapacity, Capacity, Reserve, TrimExcess, Duplicate, equality, typed arrays
/// and the exceptions. Same tests as scripts/gd/Test.gd, plus the exceptions (no engine error is printed).
/// </summary>
public partial class Test : FeatureTest
{
    protected override Task RunTests()
    {
        TestWithCapacity();
        TestReserve();
        TestCapacitySetter();
        TestTrimExcess();
        TestDuplicateAndEquality();
        TestTyped();
        TestCopyConstructors();
        TestExceptions();
        return Task.CompletedTask;
    }

    private void TestWithCapacity()
    {
        var untyped = Array.WithCapacity(100);
        ExpectEqual(untyped.Count, 0, "Array.WithCapacity(100) is empty");
        ExpectEqual(untyped.Capacity, 100, "Array.WithCapacity(100) reserves 100");
        var typed = Array.WithCapacity<int>(1000);
        ExpectEqual(typed.Count, 0, "Array.WithCapacity<int>(1000) is empty");
        ExpectEqual(typed.Capacity, 1000, "Array.WithCapacity<int>(1000) reserves 1000");
    }

    private void TestReserve()
    {
        var items = new Array();
        ExpectEqual(items.Reserve(100), Error.Ok, "Reserve(100) on empty returns Ok");
        ExpectEqual(items.Capacity, 100, "Reserve(100) on empty gives Capacity 100");
        ExpectEqual(items.Reserve(10), Error.Ok, "Reserve(10) returns Ok");
        ExpectEqual(items.Capacity, 100, "Reserve(10) after 100 keeps Capacity 100");
    }

    private void TestCapacitySetter()
    {
        var items = new Array();
        items.Capacity = 150;
        ExpectEqual(items.Capacity, 150, "Capacity = 150 sets exactly 150");
        items.Capacity = 120;
        ExpectEqual(items.Capacity, 150, "Capacity = 120 after 150 stays 150");
    }

    private void TestTrimExcess()
    {
        var items = new Array { 1, 2, 3 };
        items.Reserve(100);
        ExpectEqual(items.TrimExcess(), Error.Ok, "TrimExcess returns Ok");
        ExpectEqual(items.Capacity, items.Count, "TrimExcess makes Capacity equal to Count");
        ExpectEqual(items.Capacity, 3, "TrimExcess of 3 items gives Capacity 3");
    }

    private void TestDuplicateAndEquality()
    {
        var items = Array.WithCapacity(500);
        var copy = items.Duplicate();
        ExpectEqual(copy.Capacity, items.Capacity, "Duplicate keeps Capacity");
        var one = Array.WithCapacity(500);
        one.Add(1);
        var other = new Array { 1 };
        Expect(one.RecursiveEqual(other), "equality ignores Capacity");
    }

    private void TestCopyConstructors()
    {
        var items = new Array { 1, 2, 3 };
        var copy = new Array(items);
        ExpectEqual(copy.Count, 3, "new Array(collection) copies the items");
        ExpectEqual(copy.Capacity, 4, "new Array(collection) of 3 items reserves 4");
        var numbers = new Array<int> { 1, 2, 3, 4, 5 };
        var typedCopy = new Array<int>(numbers);
        ExpectEqual(typedCopy.Count, 5, "new Array<int>(collection) copies the items");
        ExpectEqual(typedCopy.Capacity, 8, "new Array<int>(collection) of 5 items reserves 8");
        var empty = new Array(new Array());
        ExpectEqual(empty.Capacity, 0, "a copy of an empty array reserves 0");
    }

    private void TestTyped()
    {
        var numbers = Array.WithCapacity<int>(1000);
        ExpectEqual(numbers.Reserve(2000), Error.Ok, "typed Reserve(2000) returns Ok");
        numbers.Add(1);
        ExpectEqual(numbers.TrimExcess(), Error.Ok, "typed TrimExcess returns Ok");
        ExpectEqual(numbers.Capacity, 1, "typed TrimExcess gives Capacity 1");
        ExpectEqual(numbers.Count, 1, "typed array keeps its item");
    }

    private void TestExceptions()
    {
        ExpectThrows<System.ArgumentOutOfRangeException>(() => new Array().Reserve(-1), "Reserve(-1) throws ArgumentOutOfRangeException");
        ExpectThrows<System.ArgumentOutOfRangeException>(() => Array.WithCapacity(-1), "Array.WithCapacity(-1) throws ArgumentOutOfRangeException");
        ExpectThrows<System.ArgumentOutOfRangeException>(() => Array.WithCapacity<int>(-1), "Array.WithCapacity<int>(-1) throws ArgumentOutOfRangeException");
        var items = new Array { 1, 2 };
        ExpectThrows<System.ArgumentOutOfRangeException>(() => items.Capacity = items.Count - 1, "Capacity below Count throws ArgumentOutOfRangeException");
        var locked = new Array();
        locked.MakeReadOnly();
        ExpectThrows<System.InvalidOperationException>(() => locked.Capacity = 10, "Capacity set on read-only throws InvalidOperationException");
    }

    private void ExpectThrows<TException>(System.Action action, string message) where TException : System.Exception
    {
        try
        {
            action();
            Expect(false, $"{message} (no exception)");
        }
        catch (TException)
        {
            Expect(true, message);
        }
    }
}
