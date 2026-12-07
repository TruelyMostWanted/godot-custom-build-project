using System;
using System.Linq;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using System.Threading.Tasks;
using Godot;
using Godot.Collections;
using TruelyInteractive.Checks;

namespace TruelyInteractive.PackedArrayViews;

/// <summary>Full API test of Packed Array Views (C# only). scripts/gd/Test.gd checks that GDScript still reads the same data.</summary>
public partial class Test : FeatureTest
{
    protected override async Task RunTests()
    {
        TestNineTypes();
        TestTableColumns();
        TestNoCopy();
        TestEmpty();
        TestReservedEmpty();
        TestSnapshot();
        TestDisposed();
        TestInvalidCast();
        TestGetAndCall();
        TestThread();
        TestCompat();
        TestPackedGetters();
        TestPackedGetterSharesBuffer();
        TestMultiMeshBuffer();
        await TestHttpResponseBody();
    }

    private static DataTable CreateTable()
    {
        var table = new DataTable();
        table.AddColumn("hp", Variant.Type.Int);
        table.AddColumn("speed", Variant.Type.Float);
        table.AddRow(new Dictionary { { "hp", 40 }, { "speed", 1.5 } });
        table.AddRow(new Dictionary { { "hp", 55 }, { "speed", 2.0 } });
        table.AddRow(new Dictionary { { "hp", 30 }, { "speed", 0.25 } });
        return table;
    }

    private void ExpectView<T>(Variant variant, T[] copy, string name)
        where T : unmanaged, IEquatable<T>
    {
        using PackedArray<T> view = variant.AsPackedArray<T>();
        ExpectEqual(view.Count, copy.Length, $"{name}: Count");
        Expect(view.AsReadOnlySpan().SequenceEqual(copy), $"{name}: the view equals the T[] call");
    }

    private void ExpectPacked<T>(PackedArray<T> view, T[] copy, string name)
        where T : unmanaged, IEquatable<T>
    {
        using (view)
        {
            Expect(copy.Length > 0, $"{name}: the T[] call returns data");
            ExpectEqual(view.Count, copy.Length, $"{name}: Count");
            Expect(view.AsReadOnlySpan().SequenceEqual(copy), $"{name}: the view equals the T[] call");
        }
    }

    private void ExpectThrows<TException>(Action action, string message)
        where TException : Exception
    {
        string thrown = "nothing";
        try
        {
            action();
        }
        catch (Exception exception)
        {
            thrown = exception.GetType().Name;
        }
        ExpectEqual(thrown, typeof(TException).Name, message);
    }

    private void TestNineTypes()
    {
        using Variant bytes = Variant.From(new byte[] { 1, 2, 255 });
        ExpectView(bytes, bytes.AsByteArray(), "PackedByteArray");
        using Variant ints = Variant.From(new int[] { -1, 0, int.MaxValue });
        ExpectView(ints, ints.AsInt32Array(), "PackedInt32Array");
        using Variant longs = Variant.From(new long[] { -1, 0, long.MaxValue });
        ExpectView(longs, longs.AsInt64Array(), "PackedInt64Array");
        using Variant floats = Variant.From(new float[] { 0.5f, -1.5f });
        ExpectView(floats, floats.AsFloat32Array(), "PackedFloat32Array");
        using Variant doubles = Variant.From(new double[] { 0.1, -2.5 });
        ExpectView(doubles, doubles.AsFloat64Array(), "PackedFloat64Array");
        using Variant vectors2 = Variant.From(new Vector2[] { new(1, 2), new(3, 4) });
        ExpectView(vectors2, vectors2.AsVector2Array(), "PackedVector2Array");
        using Variant vectors3 = Variant.From(new Vector3[] { new(1, 2, 3) });
        ExpectView(vectors3, vectors3.AsVector3Array(), "PackedVector3Array");
        using Variant vectors4 = Variant.From(new Vector4[] { new(1, 2, 3, 4) });
        ExpectView(vectors4, vectors4.AsVector4Array(), "PackedVector4Array");
        using Variant colors = Variant.From(new Color[] { new(0.25f, 0.5f, 0.75f, 1.0f) });
        ExpectView(colors, colors.AsColorArray(), "PackedColorArray");

        using PackedArray<long> view = longs.AsPackedArray<long>();
        ExpectEqual(view.AsReadOnlySpan()[2], long.MaxValue, "an element read through the span");
    }

    private void TestTableColumns()
    {
        DataTable table = CreateTable();
        using Variant hp = table.GetColumnValues(0);
        using Variant speed = table.GetColumnValues(1);
        ExpectView(hp, hp.AsInt64Array(), "int DataTable column");
        ExpectView(speed, speed.AsFloat64Array(), "float DataTable column");
        using PackedArray<long> view = hp.AsPackedArray<long>();
        Expect(view.AsReadOnlySpan().SequenceEqual(new long[] { 40, 55, 30 }), "int DataTable column: the stored values");
    }

    private void TestNoCopy()
    {
        DataTable table = CreateTable();
        using Variant hp = table.GetColumnValues(0);
        using PackedArray<long> first = hp.AsPackedArray<long>();
        using PackedArray<long> second = hp.AsPackedArray<long>();
        Expect(!ReferenceEquals(first, second), "every call returns its own view");
        Expect(Unsafe.AreSame(in MemoryMarshal.GetReference(first.AsReadOnlySpan()), in MemoryMarshal.GetReference(second.AsReadOnlySpan())), "two views of one Variant read the same buffer");
        using Variant again = table.GetColumnValues(0);
        using PackedArray<long> third = again.AsPackedArray<long>();
        Expect(Unsafe.AreSame(in MemoryMarshal.GetReference(first.AsReadOnlySpan()), in MemoryMarshal.GetReference(third.AsReadOnlySpan())), "a view of a second Variant of the column reads the same buffer");
    }

    private void TestEmpty()
    {
        using Variant empty = Variant.From(System.Array.Empty<long>());
        using PackedArray<long> view = empty.AsPackedArray<long>();
        ExpectEqual(view.Count, 0, "empty packed array: Count");
        Expect(view.AsReadOnlySpan().IsEmpty, "empty packed array: empty span");
    }

    private void TestReservedEmpty()
    {
        // An empty packed array that reserved memory holds a buffer, and the view a reference on it.
        var reader = (GodotObject)GD.Load<GDScript>("res://packed-array-views/scripts/gd/ColumnReader.gd").New();
        using Variant reserved = reader.Call("make_reserved_empty");
        ExpectEqual(reserved.VariantType, Variant.Type.PackedInt64Array, "reserved empty packed array: type");
        PackedArray<long> view = reserved.AsPackedArray<long>();
        ExpectEqual(view.Count, 0, "reserved empty packed array: Count");
        Expect(view.AsReadOnlySpan().IsEmpty, "reserved empty packed array: empty span");
        Expect(!Unsafe.IsNullRef(in MemoryMarshal.GetReference(view.AsReadOnlySpan())), "reserved empty packed array: the view points at the reserved buffer");
        view.Dispose();
        Expect(true, "reserved empty packed array: Dispose() without error");
        ExpectEqual(reserved.AsInt64Array().Length, 0, "reserved empty packed array: the Variant is still valid after the view");
    }

    private void TestSnapshot()
    {
        DataTable table = CreateTable();
        using Variant hp = table.GetColumnValues(0);
        using PackedArray<long> view = hp.AsPackedArray<long>();
        table.SetCell(0, 0, 99);
        table.AddRow(new Dictionary { { "hp", 1 }, { "speed", 1.0 } });
        ExpectEqual(view.AsReadOnlySpan()[0], 40L, "a view taken before an engine write keeps the old value");
        ExpectEqual(view.Count, 3, "a view taken before an added row keeps its Count");
        ExpectEqual(table.GetCell(0, 0).AsInt64(), 99L, "the table has the new value");
        using Variant after = table.GetColumnValues(0);
        using PackedArray<long> viewAfter = after.AsPackedArray<long>();
        Expect(viewAfter.AsReadOnlySpan().SequenceEqual(new long[] { 99, 55, 30, 1 }), "a view taken after the write has the new values");
    }

    private void TestDisposed()
    {
        using Variant longs = Variant.From(new long[] { 1, 2, 3 });
        PackedArray<long> view = longs.AsPackedArray<long>();
        view.Dispose();
        ExpectThrows<ObjectDisposedException>(() => _ = view.Count, "Count on a disposed view");
        ExpectThrows<ObjectDisposedException>(() => _ = view.AsReadOnlySpan().Length, "AsReadOnlySpan() on a disposed view");
        view.Dispose();
        Expect(true, "a second Dispose() does nothing");
        Expect(longs.AsInt64Array().SequenceEqual(new long[] { 1, 2, 3 }), "the Variant still holds the data after the view was disposed");
    }

    private void TestInvalidCast()
    {
        Variant longs = Variant.From(new long[] { 1, 2, 3 });
        ExpectThrows<InvalidCastException>(() => longs.AsPackedArray<int>(), "PackedInt64Array as PackedArray<int>");
        ExpectThrows<InvalidCastException>(() => longs.AsPackedArray<double>(), "PackedInt64Array as PackedArray<double>");
        ExpectThrows<InvalidCastException>(() => longs.AsPackedArray<short>(), "short is none of the nine types");
        ExpectThrows<InvalidCastException>(() => longs.AsPackedArray<Vector2I>(), "Vector2I is none of the nine types");
        try
        {
            longs.AsPackedArray<int>();
        }
        catch (InvalidCastException exception)
        {
            ExpectEqual(exception.Message, "Cannot view a Variant of type PackedInt64Array as PackedArray<Int32>.", "the message names both types");
        }

        Variant number = Variant.From(5);
        ExpectThrows<InvalidCastException>(() => number.AsPackedArray<long>(), "a Variant with an int");
        Variant strings = Variant.From(new string[] { "a" });
        ExpectThrows<InvalidCastException>(() => strings.AsPackedArray<byte>(), "a PackedStringArray has no view");
        Variant array = Variant.From(new Godot.Collections.Array { 1, 2 });
        ExpectThrows<InvalidCastException>(() => array.AsPackedArray<long>(), "an Array is not converted");
        Variant nothing = default;
        ExpectThrows<InvalidCastException>(() => nothing.AsPackedArray<long>(), "a default Variant");
        longs.Dispose();
        ExpectThrows<InvalidCastException>(() => longs.AsPackedArray<long>(), "a Variant disposed through this struct copy");
        number.Dispose();
        strings.Dispose();
        array.Dispose();
    }

    private void TestGetAndCall()
    {
        var holder = new Node();
        holder.SetMeta("values", new long[] { 7, 8, 9 });
        using (Variant stored = holder.GetMeta("values"))
        {
            ExpectView(stored, new long[] { 7, 8, 9 }, "a packed array from Get");
        }
        holder.Free();

        var reader = (GodotObject)GD.Load<GDScript>("res://packed-array-views/scripts/gd/ColumnReader.gd").New();
        using Variant made = reader.Call("make_floats");
        ExpectView(made, new float[] { 0.5f, 1.5f, 2.5f }, "a packed array from Call");
    }

    private void TestThread()
    {
        using Variant longs = Variant.From(Enumerable.Range(0, 10_000).Select(i => (long)i).ToArray());
        using PackedArray<long> view = longs.AsPackedArray<long>();
        long sum = Task.Run(() =>
        {
            long total = 0;
            foreach (long value in view.AsReadOnlySpan())
            {
                total += value;
            }
            return total;
        }).GetAwaiter().GetResult();
        ExpectEqual(sum, 49_995_000L, "a view read on another thread");

        long count = Task.Run(() =>
        {
            using PackedArray<long> other = longs.AsPackedArray<long>();
            return (long)other.Count;
        }).GetAwaiter().GetResult();
        ExpectEqual(count, 10_000L, "a view created and disposed on another thread");
    }

    private void TestCompat()
    {
        DataTable table = CreateTable();
        var reader = (GodotObject)GD.Load<GDScript>("res://packed-array-views/scripts/gd/ColumnReader.gd").New();
        long[] hpBefore = table.GetColumnValues(0).AsInt64Array();
        double[] speedBefore = table.GetColumnValues(1).AsFloat64Array();

        Variant hp = table.GetColumnValues(0);
        Variant speed = table.GetColumnValues(1);
        PackedArray<long> hpView = hp.AsPackedArray<long>();
        PackedArray<double> speedView = speed.AsPackedArray<double>();

        Expect(table.GetColumnValues(0).AsInt64Array().SequenceEqual(hpBefore), "while a view lives: the long[] call returns the same values");
        Expect(table.GetColumnValues(1).AsFloat64Array().SequenceEqual(speedBefore), "while a view lives: the double[] call returns the same values");
        ExpectEqual(reader.Call("sum_int_column", table, 0).AsInt64(), 125L, "while a view lives: GDScript reads the same int column");
        ExpectEqual(reader.Call("sum_float_column", table, 1).AsDouble(), 3.75, "while a view lives: GDScript reads the same float column");

        reader.Call("write_cell", table, 1, 0, 60);
        ExpectEqual(hpView.AsReadOnlySpan()[1], 55L, "while a view lives: a GDScript write does not change the view");
        ExpectEqual(reader.Call("sum_int_column", table, 0).AsInt64(), 130L, "while a view lives: GDScript reads its own write");
        Expect(table.GetColumnValues(0).AsInt64Array().SequenceEqual(new long[] { 40, 60, 30 }), "while a view lives: the long[] call returns the written values");

        hpView.Dispose();
        speedView.Dispose();
        hp.Dispose();
        speed.Dispose();

        Expect(table.GetColumnValues(0).AsInt64Array().SequenceEqual(new long[] { 40, 60, 30 }), "after the view: the long[] call returns the same values");
        Expect(table.GetColumnValues(1).AsFloat64Array().SequenceEqual(speedBefore), "after the view: the double[] call returns the same values");
        ExpectEqual(reader.Call("sum_int_column", table, 0).AsInt64(), 130L, "after the view: GDScript reads the same int column");
        ExpectEqual(reader.Call("sum_float_column", table, 1).AsDouble(), 3.75, "after the view: GDScript reads the same float column");
    }

    private void TestPackedGetters()
    {
        Image image = Image.CreateEmpty(4, 4, false, Image.Format.Rgba8);
        image.Fill(new Color(0.25f, 0.5f, 0.75f, 1.0f));
        ExpectPacked(image.GetDataPacked(), image.GetData(), "Image.GetDataPacked()");

        var stream = new StreamPeerBuffer();
        stream.DataArray = new byte[] { 1, 2, 3, 250 };
        ExpectPacked(stream.GetDataArrayPacked(), stream.GetDataArray(), "StreamPeerBuffer.GetDataArrayPacked()");

        var heightMap = new HeightMapShape3D();
        heightMap.MapWidth = 2;
        heightMap.MapDepth = 2;
        heightMap.MapData = new float[] { 0.5f, 1.0f, 1.5f, 2.0f };
        ExpectPacked(heightMap.GetMapDataPacked(), heightMap.GetMapData(), "HeightMapShape3D.GetMapDataPacked()");

        var concave = new ConcavePolygonShape3D();
        concave.SetFaces(new Vector3[] { new(0, 0, 0), new(1, 0, 0), new(0, 0, 1) });
        ExpectPacked(concave.GetFacesPacked(), concave.GetFaces(), "ConcavePolygonShape3D.GetFacesPacked()");

        var navigationMesh = new NavigationMesh();
        navigationMesh.SetVertices(new Vector3[] { new(0, 0, 0), new(2, 0, 0), new(0, 0, 2) });
        ExpectPacked(navigationMesh.GetVerticesPacked(), navigationMesh.GetVertices(), "NavigationMesh.GetVerticesPacked()");

        var navigationPolygon = new NavigationPolygon();
        navigationPolygon.Vertices = new Vector2[] { new(0, 0), new(8, 0), new(0, 8) };
        ExpectPacked(navigationPolygon.GetVerticesPacked(), navigationPolygon.GetVertices(), "NavigationPolygon.GetVerticesPacked()");

        var geometry = new NavigationMeshSourceGeometryData3D();
        geometry.SetVertices(new float[] { 0, 0, 0, 1, 0, 0, 0, 0, 1 });
        geometry.SetIndices(new int[] { 0, 1, 2 });
        ExpectPacked(geometry.GetVerticesPacked(), geometry.GetVertices(), "NavigationMeshSourceGeometryData3D.GetVerticesPacked()");
        ExpectPacked(geometry.GetIndicesPacked(), geometry.GetIndices(), "NavigationMeshSourceGeometryData3D.GetIndicesPacked()");

        var occluder = new ArrayOccluder3D();
        occluder.SetArrays(new Vector3[] { new(0, 0, 0), new(1, 0, 0), new(0, 1, 0) }, new int[] { 0, 1, 2 });
        ExpectPacked(occluder.GetVerticesPacked(), occluder.GetVertices(), "Occluder3D.GetVerticesPacked()");
        ExpectPacked(occluder.GetIndicesPacked(), occluder.GetIndices(), "Occluder3D.GetIndicesPacked()");

        var font = new FontFile();
        Error fontError = font.LoadDynamicFont("res://font-files/resources/fonts/JetBrainsMono_Subset.ttf");
        ExpectEqual(fontError, Error.Ok, "FontFile.LoadDynamicFont() of the shared fixture");
        ExpectPacked(font.GetDataPacked(), font.GetData(), "FontFile.GetDataPacked()");

        var arrays = new Godot.Collections.Array();
        arrays.Resize((int)Mesh.ArrayType.Max);
        arrays[(int)Mesh.ArrayType.Vertex] = new Vector3[] { new(0, 0, 0), new(1, 0, 0), new(0, 1, 0) };
        var importerMesh = new ImporterMesh();
        importerMesh.AddSurface(Mesh.PrimitiveType.Triangles, arrays, lods: new Dictionary { { 0.5f, new int[] { 0, 1, 2 } } });
        ExpectEqual(importerMesh.GetSurfaceLodCount(0), 1, "ImporterMesh has one LOD");
        ExpectPacked(importerMesh.GetSurfaceLodIndicesPacked(0, 0), importerMesh.GetSurfaceLodIndices(0, 0), "ImporterMesh.GetSurfaceLodIndicesPacked()");
    }

    private void TestPackedGetterSharesBuffer()
    {
        Image image = Image.CreateEmpty(16, 16, false, Image.Format.Rgba8);
        using PackedArray<byte> first = image.GetDataPacked();
        using PackedArray<byte> second = image.GetDataPacked();
        Expect(Unsafe.AreSame(in MemoryMarshal.GetReference(first.AsReadOnlySpan()), in MemoryMarshal.GetReference(second.AsReadOnlySpan())), "two GetDataPacked() views read the same buffer");
        image.SetPixel(0, 0, new Color(1, 0, 0, 1));
        ExpectEqual(first.AsReadOnlySpan()[0], (byte)0, "a view taken before SetPixel keeps the old value");
        ExpectEqual(image.GetData()[0], (byte)255, "the GetData() call has the new value");
        Expect(!ClassDB.ClassHasMethod("Image", "get_data_packed"), "no get_data_packed in ClassDB");
    }

    private void TestMultiMeshBuffer()
    {
        var multiMesh = new MultiMesh();
        multiMesh.TransformFormat = MultiMesh.TransformFormatEnum.Transform3D;
        multiMesh.UseColors = true;
        multiMesh.InstanceCount = 3;
        for (int i = 0; i < 3; i++)
        {
            multiMesh.SetInstanceTransform(i, new Transform3D(Basis.Identity, new Vector3(i, i * 2, i * 3)));
            multiMesh.SetInstanceColor(i, new Color(i * 0.25f, 0.5f, 0.75f, 1.0f));
        }
        // The headless checks use the dummy renderer, which keeps no MultiMesh buffer: both calls return
        // an empty array there. With a real renderer both return 3 x 16 floats.
        float[] copy = multiMesh.GetBuffer();
        using PackedArray<float> view = multiMesh.GetBufferPacked();
        ExpectEqual(view.Count, copy.Length, "MultiMesh.GetBufferPacked(): Count");
        Expect(view.AsReadOnlySpan().SequenceEqual(copy), "MultiMesh.GetBufferPacked(): the view equals the T[] call");
    }

    private async Task TestHttpResponseBody()
    {
        var server = new Godot.HttpServer();
        server.AddRoute(HttpClient.Method.Get, "/body", Callable.From<HttpServerRequest, HttpServerResponse>((request, response) => response.SendText(200, "packed body")));
        ExpectEqual(server.Listen(0), Error.Ok, "the HTTP server listens");
        var http = new HttpRequest();
        AddChild(http);
        var responses = new System.Collections.Generic.List<HttpResponse>();
        http.ResponseReceived += responses.Add;
        http.Request($"http://127.0.0.1:{server.GetLocalPort()}/body");
        for (int frames = 0; responses.Count == 0 && frames < 600; frames++)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        ExpectEqual(responses.Count, 1, "the HTTP request returns a response");
        ExpectPacked(responses[0].GetBodyPacked(), responses[0].GetBody(), "HttpResponse.GetBodyPacked()");
        http.QueueFree();
        server.Stop();
    }
}
