//TEST:COMPARE_COMPUTE(filecheck-buffer=CHECK):-cpu -output-using-type
//TEST:COMPARE_COMPUTE(filecheck-buffer=CHECK):-vk -output-using-type

// A `<` after a member access that names a value is a comparison, even when a
// later `>` is followed by `(`. For example, `uv.y < a || uv.y > (a)` must not be
// parsed as the generic application `uv.y<a || uv.y>(a)`. A member access that
// names a generic method is still a generic application.

struct Foo
{
    int bar<int N>() { return N; }
}

interface IScaler
{
    property float p { get; }
    float scale<let N : int>(float x);
    float scale<let N : int>(float x, float y);
}

struct Scaler : IScaler
{
    float v;
    property float p
    {
        get { return v; }
    }
    float scale<let N : int>(float x) { return x * N; }
    float scale<let N : int>(float x, float y) { return x * N + y; }
}

struct Holder
{
    IScaler scaler;
}

//TEST_INPUT: set inputBuffer = ubuffer(data=[0.25 0.5 0.75 0.503], stride=4)
RWStructuredBuffer<float> inputBuffer;

//TEST_INPUT: set outputBuffer = out ubuffer(data=[0 0 0 0 0 0 0 0 0 0 0], stride=4)
RWStructuredBuffer<int> outputBuffer;

[numthreads(1, 1, 1)]
void computeMain()
{
    float2 uv = float2(inputBuffer[0], inputBuffer[1]);
    float a = inputBuffer[2];
    float ay = inputBuffer[3];

    // CHECK: 1
    outputBuffer[0] = (uv.y < a || uv.y > (a)) ? 1 : 0;
    // CHECK-NEXT: 0
    outputBuffer[1] = (uv.y < uv.x || uv.y > (a)) ? 1 : 0;
    // CHECK-NEXT: 1
    outputBuffer[2] = (uv.y < uv.x || uv.y > (uv.x)) ? 1 : 0;

    // The first clause is false here, so the result comes from the second.
    // CHECK-NEXT: 1
    outputBuffer[3] =
        (uv.y > ay && uv.y < ay + 0.006 || uv.y > (1.0 - ay) && uv.y < 1.0 - ay + 0.006) ? 1 : 0;

    float2x2 m = float2x2(inputBuffer[0], inputBuffer[1], inputBuffer[2], inputBuffer[3]);
    // CHECK-NEXT: 1
    outputBuffer[4] = (m._m11 < m._m00 || m._m11 > (m._m00)) ? 1 : 0;

    float f = inputBuffer[2];
    // CHECK-NEXT: 1
    outputBuffer[5] = (f.x < uv.y || f.x > (uv.y)) ? 1 : 0;

    Tuple<float, int> t = makeTuple(inputBuffer[2], 0);
    // CHECK-NEXT: 0
    outputBuffer[6] = (t._0 < a || t._0 > (a)) ? 1 : 0;

    Foo foo;
    // CHECK-NEXT: 3
    outputBuffer[7] = foo.bar<3>();

    // Members of an interface-typed field: `h.scaler.p` is a value and
    // `h.scaler.scale` is an overloaded generic method.
    Scaler scaler;
    scaler.v = inputBuffer[2];
    Holder h;
    h.scaler = scaler;
    // CHECK-NEXT: 1
    outputBuffer[8] = (h.scaler.p < uv.y || h.scaler.p > (uv.y)) ? 1 : 0;
    // CHECK-NEXT: 6
    outputBuffer[9] = int(h.scaler.scale<3>(2.0));
    // CHECK-NEXT: 5
    outputBuffer[10] = int(h.scaler.scale<2>(2.0, 1.0));
}
