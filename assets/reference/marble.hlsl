Texture2D stone : register(t0);
SamplerState linearClamp : register(s0);

cbuffer Marble : register(b0)
{
    float phase;
    float3 padding;
};

struct Pixel
{
    float4 position : SV_POSITION;
    float4 color : COLOR0;
    float2 uv : TEXCOORD0;
};

float highlight(float angle)
{
    float light = 0.5 + 0.5 * cos(angle);
    return light * light * light * light;
}

float4 main(Pixel input) : SV_Target
{
    // Source pixels keep the vein displacement proportional at every menu scale.
    uint width, height;
    stone.GetDimensions(width, height);
    float2 size = float2(width, height);
    float2 p = input.uv * size;
    float2 border = min(p, size - p);
    float interior = smoothstep(0.0, 16.0, border.x) * smoothstep(0.0, 6.0, border.y);

    // The photographed veins rise to the right. Most motion follows this direction.
    float2 tangent = float2(0.914, -0.407);
    float2 normal = float2(0.407, 0.914);
    float a = dot(p, float2(0.014, 0.052));
    float b = dot(p, float2(-0.010, 0.041)) + 0.65;
    float drift = 3.30 * (sin(a + phase) - sin(a))
                + 0.85 * (sin(b - 2.0 * phase) - sin(b));
    float ripple = 1.40 * (sin(b + phase) - sin(b))
                 + 0.45 * (cos(a - 2.0 * phase) - cos(a));
    float2 uv = saturate(input.uv + interior * (tangent * drift + normal * ripple) / size);
    float4 base = stone.Sample(linearClamp, uv);

    // Light only the existing grain. Subtract the resting light to reproduce the
    // original material exactly at phase zero and at the end of each loop.
    float grain = base.r;
    float slope = stone.Sample(linearClamp, uv + normal / size).r
                - stone.Sample(linearClamp, uv - normal / size).r;
    float lamp = p.x * 0.023 + p.y * 0.047;
    float glint = highlight(lamp - phase) - highlight(lamp);
    float shimmer = smoothstep(0.10, 0.50, grain) * (0.10 * grain * glint + 0.14 * slope * sin(phase));
    return float4(saturate(base.rgb + interior * shimmer), base.a) * input.color;
}
