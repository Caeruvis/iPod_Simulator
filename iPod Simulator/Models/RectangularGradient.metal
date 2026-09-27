//
//  RectangularGradient.metal
//  iPod Simulator
//
//  Created by 杨哲仁 on 2026/4/25.
//

#include <metal_stdlib>
using namespace metal;

// position: 当前像素坐标
// size: 视图尺寸
// inner / outer: 中心色 / 边缘色
[[ stitchable ]]
half4 rectangularGradient(float2 position,
                          float2 size,
                          half4 inner,
                          half4 outer)
{
    float2 center = size * 0.5;

    float dx = abs(position.x - center.x) / center.x;
    float dy = abs(position.y - center.y) / center.y;

    float t = max(dx, dy);   // 关键：矩形等距

    return mix(inner, outer, half(t));
}
