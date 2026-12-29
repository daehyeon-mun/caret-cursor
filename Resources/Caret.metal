#include <metal_stdlib>
using namespace metal;

// All points are in the toy's local frame. Y is up, Z faces the camera.
struct Pose {
    float4 rotation; // yaw, bank, pitch, height scale
    float4 gait;     // forward stride, left lift, right lift, spread
    float4 face;     // eye style, mouth style, blush, frame offset
    float4 hat;      // type, flop, bounce, vertical offset of the whole toy
    float4 shades;   // lift, removal, gaze, blink
    float4 detail;   // mouth opening, brow lift, embarrassed blush, rest
};

float2 turn(float2 p, float a) {
    float c = cos(a), s = sin(a);
    return float2(c*p.x-s*p.y,s*p.x+c*p.y);
}

float join(float a, float b, float radius) {
    float w = max(0.f, radius-abs(a-b));
    return min(a,b) - .25*w*w/radius;
}

float limb(float3 p, float3 foot) {
    float3 a = float3(0,.13,0);
    float3 v = foot-a;
    float along = dot(p-a,v)/dot(v,v);
    float radial = length(p-a-v*along);
    float h = saturate(along - .142*radial/sqrt(dot(v,v)*(dot(v,v)-.142*.142)));
    return length(p-a-v*h) - mix(.485f,.343f,h);
}

float2 nearest(float2 a, float d, float id) {
    return a.x < d ? a : float2(d,id);
}

float sdBox(float2 p, float2 b) {
    float2 d = abs(p)-b;
    return min(max(d.x,d.y),0.f)+length(max(d,0.f));
}

float capsule(float2 p,float2 a,float2 b) {
    float2 v=b-a;
    return length(p-a-v*saturate(dot(p-a,v)/dot(v,v)));
}

float3 framePoint(float3 p, constant Pose &u) {
    float a = u.shades.x;
    bool bare = u.hat.x < .5;
    p.y -= .119 + u.face.w*(1-a) + (bare ? .277 : .328)*a + .08*sin(a*3.14159);
    p.z -= .575 + (bare ? -.131 : .018)*a + .13*sin(a*3.14159);
    p.yz = turn(p.yz,a*.31);
    p.z += p.x*p.x*.55;
    return p;
}

float sunglasses(float3 p, constant Pose &u) {
    float3 g = framePoint(p,u);
    float2 eye = float2(abs(g.x)-.196,g.y);
    float lens = sdBox(eye,float2(.075,.048))-.086;
    float frame = min(lens,sdBox(float2(g.x,g.y-.037),float2(.366,.021)));
    float shape = max(frame,abs(g.z)-.014)-.017;
    float side = capsule(float2(abs(g.x),g.z),float2(.338,0),float2(.461,-.18));
    shape = min(shape,length(float2(side,g.y-.036))-.023);
    return shape*.78;
}

float2 toy(float3 p, constant Pose &u, bool glasses) {
    float x = .542+u.gait.w;
    float left = limb(p,float3(-x,-.51+u.gait.y,u.gait.x));
    float right = limb(p,float3(x,-.51+u.gait.z,-u.gait.x));
    float d = join(left,right,.155);
    if (p.z < 0) {
        float sway = .38*u.gait.x*clamp(p.x/.18,-1.f,1.f);
        float3 cheek = float3(abs(p.x)-.181,(p.y+.214)*1.07,(p.z+.268+sway)*1.13);
        d = join(d,length(cheek)-.218,.064);
    }
    float2 hit = float2(d,1);
    if (glasses) hit = nearest(hit,sunglasses(p,u),5);
    if (u.hat.x > 2.5) {
        // Sideways flat bill, button, folded bandana and brass hoop.
        float3 hoop = p - float3(-.558,-.056,.305);
        hit = nearest(hit,length(float2(length(hoop.xy)-.078,hoop.z))-.025,9);
        p.y -= u.hat.z*.52;
        p.xy = turn(p.xy,-.164);
        float3 q = p-float3(0,.51,0);
        float cap = max(length(q*float3(.91,1,1))-.482,-q.y-.061);
        hit = nearest(hit,cap,6);
        hit = nearest(hit,length(p-float3(0,.993,0))-.054,6);
        float band = length(float2(length(p.xz*float2(1,1.07))-.425,(p.y-.397)*.92))-.097;
        hit = nearest(hit,band,7);
        float3 bill = p-float3(.405,.51,-.135);
        float brim = max(length(bill.xz*float2(1,.94))-.456,abs(bill.y-.11*bill.x)-.025)-.023;
        hit = nearest(hit,brim,8);
        hit = nearest(hit,length(p-float3(-.49,.39,-.055))-.1,7);
        float2 knot = turn(p.xy-float2(-.52,.392),u.hat.y);
        float ends = min(capsule(knot,float2(0),float2(-.224,.089)),capsule(knot,float2(0),float2(-.19,-.122)));
        return nearest(hit,length(float2(ends,p.z+.072))-.046,7);
    }
    if (u.hat.x < .5 || p.y < .01) return hit;
    p.y -= u.hat.z;
    p.xy = turn(p.xy,.125);
    // Plush brim, folded crown and swinging pom.
    float r = length(float2(p.x,p.z*1.1));
    float brim = length(float2(r-.416,(p.y-.421)*.98))-.133;
    hit = nearest(hit,brim,2);
    float3 q = p-float3(.008,.516,0);
    q.x -= .13*max(0.f,q.y);
    float crown = length(q*float3(1,1.04,1.1))-.451;
    if (u.hat.x < 1.5) {
        float3 b = float3(.35,.713,.0), tip = float3(.68+u.hat.y*.32,.446+u.hat.y,.07);
        float3 v = tip-b;
        float k = saturate(dot(p-b,v)/dot(v,v));
        float fold = length(p-b-v*k)-mix(.159f,.086f,k);
        crown = join(crown,fold,.075);
        hit = nearest(hit,length(p-tip)-.159,2);
    } else {
        hit = nearest(hit,length(p-float3(.155,.96+u.hat.y*.3,0))-.143,4);
    }
    return nearest(hit,crown,3);
}

float ink(float d, float aa) { return 1-smoothstep(-aa,aa,d); }

// A round lobe mirrored at the notch and a tangent to the pointed tip.
float heart(float2 p) {
    float2 lobe = float2(abs(p.x)-.062,p.y-.039);
    return lobe.y > min(0.f,-1.073f*lobe.x)
        ? length(lobe)-.067 : dot(lobe,float2(.731,-.682))-.067;
}

float3 paint(float3 p, float3 n, float id, float aa, constant Pose &u) {
    constexpr float3 sky(.733,.867,1), blue(.015,.395,.898), navy(.004,.176,.489);
    constexpr float3 pink(1,.37,.48), white(1,.99,1);
    if (id == 2) return u.hat.x < 1.5 ? white : float3(1,.63,.06);
    if (id == 3) return u.hat.x < 1.5 ? float3(.99,.028,.127) : float3(1,.76,.105);
    if (id == 4) return float3(1,.38,.12);
    bool gang = u.hat.x > 2.5;
    constexpr float3 denim(.079,.099,.162), gold(1,.72,.106);
    if (id == 5) {
        float3 g = framePoint(p,u);
        float2 h = float2(g.x-sign(g.x)*.196,g.y);
        float stripe = capsule(h,float2(-.063,-.059),float2(-.023,.062))-.031;
        float3 lens = mix(gang ? denim : navy,gang ? float3(.18,.22,.29) : blue,saturate(.72+g.y*2));
        if (u.face.x == 5 && u.shades.x < .5) {
            return mix(lens,float3(1,.19,.40),ink(heart(h*1.15),aa));
        }
        return mix(lens,white,ink(stripe,aa));
    }
    if (id == 9) return gold;
    if (id == 8) return float3(.092,.131,.20);
    if (id == 6 || id == 7) {
        p.y -= u.hat.z*.52;
        float2 q = turn(p.xy,-.164);
        if (id == 6) {
            float emblem = capsule(float2(abs(q.x+.095),q.y),float2(.092,.636),float2(0,.78))-.032;
            return p.z > .15 ? mix(denim,gold,ink(emblem,aa)) : denim;
        }
        float2 mark = float2(fract(atan2(p.z,p.x)*3.5)*.139-.0695,q.y-.395);
        float diamond = abs(abs(mark.x)+abs(mark.y)-.039)-.008;
        return mix(float3(.93,.084,.147),white,ink(diamond,aa));
    }
    float3 color = mix(blue,sky,smoothstep(.68-aa,.68+aa,abs(n.z)));
    if (u.detail.w > 0 && n.y < -.6 && p.y < -.61) {
        // Soles face the viewer when the toy lies on its back.
        float2 sole = float2(abs(p.x)-.46,p.z);
        float patch = length(sole*float2(1,1.18))-.197;
        color = mix(color,float3(.27,.62,.99),u.detail.w*ink(patch,aa));
    }
    if (p.z < 0) {
        // Keep the blue piping on the outer edge, even over the rounded back.
        float3 back = float3(p.xy,0);
        float x = .542+u.gait.w;
        float border = join(limb(back,float3(-x,-.51+u.gait.y,0)),limb(back,float3(x,-.51+u.gait.z,0)),.155);
        return mix(blue,sky,ink(border+.087,aa));
    }
    float2 f = p.xy;
    f.y += .078;
    float2 eye = float2(f.x-sign(f.x)*.204,f.y-.164);
    float blush = length(float2((abs(f.x)-.327)*.61,f.y-.022));
    color = mix(color,float3(1,.45,.57),u.face.z*(1-smoothstep(.026,.092,blush)));
    color = mix(color,float3(1,.58,.68),u.face.z*.58*ink(blush-.045,aa));
    if (u.detail.z > 0) {
        float heat = 1-smoothstep(.025,.31,length(float2((abs(f.x)-.259)*.67,f.y-.015)));
        color = mix(color,float3(1,.305,.386),heat*u.detail.z*.88);
        float2 stripe = float2(fract((abs(f.x)-f.y*.35)*21)-.5,f.y-.029);
        float hatching = max(abs(stripe.x)*.052-.009,abs(stripe.y)-.045);
        color = mix(color,float3(.95,.07,.14),ink(hatching,aa)*u.detail.z*ink(abs(abs(f.x)-.298)-.075,aa));
    }
    if (gang) {
        float2 scar = turn(f-float2(.368,-.024),.61);
        float cut = capsule(scar,float2(0,-.09),float2(0,.09))-.014;
        cut = min(cut, capsule(float2(scar.x,abs(scar.y)),float2(-.032,.037),float2(.034,.037))-.009);
        color = mix(color,float3(.435,.139,.218),ink(cut,aa));
    }
    int eyes = int(u.face.x);
    float2 pupil = eye-float2(u.shades.z,0);
    float3 dark = float3(.028,.067,.174);
    float3 pigment = dark;
    float mark;
    if (eyes == 1 || (eyes == 2 && f.x>0)) {
        float x = min(abs(eye.x),.078f);
        mark = length(float2(abs(eye.x)-x,eye.y-.036+9*x*x))-.024;
    } else if (u.shades.w>.7 && (u.face.y == 7 || u.face.y == 8)) {
        mark = capsule(float2(eye.x*sign(f.x),abs(eye.y)),float2(-.052,0),float2(.057,.05))-.023;
    } else if (eyes == 3 || eyes == 8 || u.shades.w>.7) {
        float x = min(abs(eye.x),.076f);
        mark = length(float2(abs(eye.x)-x,eye.y+.023-5.5*x*x))-.020;
    } else if (eyes == 4) {
        mark = capsule(abs(eye),float2(.0),float2(.063))-.024;
    } else if (eyes == 5) {
        mark = heart(eye);
        pigment = float3(1,.08,.315);
    } else {
        float radius = eyes == 7 ? .099 : .09;
        float2 q = pupil;
        q.y = (q.y+.007)/(1-.74*u.shades.w+.09*u.detail.y);
        mark = length(q*float2(1,.84))-radius;
        if (eyes == 6) mark = max(mark,eye.y-.055-eye.x*sign(f.x)*.50-.029*u.detail.y);
        if (eyes == 9 && f.x>0) {
            mark = capsule(float2(abs(eye.x),eye.y),float2(0,.025),float2(.074,-.012))-.022;
        } else {
            float glints = min(length(q-float2(-.028,.038))-.032,length(q-float2(.039,-.032))-.014);
            float3 iris = mix(dark,float3(.105,.36,.68),1-smoothstep(-.103,-.029,q.y));
            pigment = mix(iris,white,ink(glints,aa));
        }
    }
    color = mix(color,pigment,ink(mark,aa));
    if (eyes == 6 || eyes == 7 || eyes == 8) {
        float2 brow = float2(eye.x*sign(f.x),eye.y);
        float slope = eyes == 6 ? .039 : -.023;
        float y = eyes == 6 ? (f.x>0 ? .101 : .124) : .126;
        y += u.detail.y*(f.x>0 ? .044 : .023);
        float x = clamp(brow.x,-.056f,.056f);
        float line = length(float2(brow.x-x,brow.y-y-slope*x/.056+3*x*x))-.015;
        color = mix(color,dark,ink(line,aa));
    }
    float2 m=f+float2(0,.066+(eyes == 0 && u.face.y == 0 ? .053 : 0));
    float mouth = capsule(float2(abs(m.x),m.y),float2(0),float2(.11,0))-.025;
    int expression = int(u.face.y);
    if (expression == 0) {
        float2 a=float2(abs(m.x),m.y-.21);
        float2 v=normalize(float2(.83,-.56));
        mouth = length(a-.21*(a.x*(-v.y) > -a.y*v.x ? v : normalize(a)))-.039;
    } else if (expression == 1) {
        mouth = max(length(m*float2(.82,1))-.114,m.y-.018+1.1*m.x*m.x)-.009;
    } else if (expression == 2) {
        mouth = length(m*float2(1.14,1))-.049;
    } else if (expression == 3) {
        mouth = max(abs(m.x)-.136,abs(m.y-.024*cos(43*m.x))-.02);
    } else if (expression == 4) {
        mouth = max(abs(m.x)-.134,abs(m.y-.026-1.9*(m.x+.066)*(m.x+.066))-.024);
    } else if (expression == 5) {
        float2 lip = float2(abs(m.x)-.052,m.y);
        float x = clamp(lip.x,-.052f,.052f);
        mouth = length(float2(lip.x-x,lip.y+.016-12*x*x))-.019;
    }
    if (expression == 7) {
        // A little intake of breath flattens into pursed lips on landing.
        float open = u.detail.x;
        float2 radii = float2(.046+.017*abs(open),.037+.036*open);
        radii.y = max(.018f,radii.y);
        mouth = (length(m/radii)-1)*min(radii.x,radii.y);
    }
    if (expression == 6 || expression == 8) {
        bool tap = expression == 8;
        float2 lip = turn(m,tap ? .055 : -.17);
        float jaw = .028*u.detail.x;
        float depth = (tap ? .049 : .066)+jaw;
        float width = tap ? .102 : .135;
        float2 q = lip-float2(0,.024-depth);
        q.y -= (tap ? -.85 : 1.58)*q.x*q.x;
        mouth = (length(float2(q.x/width,q.y/depth))-1)*depth;
        if (!tap) mouth = min(mouth,capsule(lip,float2(.069,.005),float2(.139,.049))-.017);
        color = mix(color,navy,ink(mouth,aa));
        // Flat enamel edge, a warm lower bevel and a small reflected highlight.
        float2 tooth = lip-float2(.046,-.018);
        float edge = sdBox(tooth,float2(.030,.027))-.012;
        float3 enamel = mix(float3(.97,.51,.025),float3(1,.88,.21),smoothstep(-.036,.009,tooth.y));
        enamel = mix(enamel,float3(1,1,.84),ink(length(tooth-float2(-.017,.015))-.012,aa));
        return mix(color,enamel,ink(max(edge,mouth+.008),aa));
    }
    color = mix(color,navy,ink(mouth,aa));
    if (expression == 1) color = mix(color,pink,ink(max(mouth+.014,length(m-float2(.009,-.127))-.077),aa));
    return color;
}

float4 traceCaret(float3 origin, float3 ray, float3 scale, float px, constant Pose &u, bool glasses) {
    float t = .27;
    float2 hit;
    float3 p;
    for (int i=0; i<88; i++) {
        p = origin+t*ray;
        hit = toy(p,u,glasses);
        if (hit.x < max(.0008f,px*.17f)) break;
        t += hit.x*.78;
        if (t>3.15) return float4(0);
    }
    if (hit.x > max(.0015f,px*.3f)) return float4(0);
    float2 e = float2(.002,0);
    float3 n = normalize(float3(toy(p+e.xyy,u,glasses).x-toy(p-e.xyy,u,glasses).x,
        toy(p+e.yxy,u,glasses).x-toy(p-e.yxy,u,glasses).x,
        toy(p+e.yyx,u,glasses).x-toy(p-e.yyx,u,glasses).x));
    float3 albedo = paint(p,n,hit.y,px*.69,u);
    float occ = saturate((.12-toy(p+n*.12,u,glasses).x)*3.5 + (.31-toy(p+n*.31,u,glasses).x)*.68);
    n = normalize(n/scale);
    n.xz = turn(n.xz,-u.rotation.x);
    n.yz = turn(n.yz,u.rotation.z);
    n.xy = turn(n.xy,u.rotation.y);
    float3 light = normalize(float3(-.48,.79,.56));
    float diffuse = saturate(.5+.5*dot(n,light));
    float rim = pow(1-saturate(n.z),3.f);
    float spec = pow(saturate(dot(n,normalize(light+float3(0,0,1)))),24.f);
    float3 rgb = albedo*(.58+.51*diffuse)*(1-.64*occ);
    rgb += (.095*spec+.18*rim)*float3(.87,.95,1);
    return float4(saturate(rgb),1);
}

kernel void drawCaret(device uchar4 *out [[buffer(0)]], constant Pose &u [[buffer(1)]],
                      uint2 pixel [[thread_position_in_grid]], uint2 size [[threads_per_grid]]) {
    float px = 3.6/size.x;
    float2 xy = (float2(pixel)+.5-float2(size)*.5)*float2(px,-px);
    float3 origin = float3(xy.x,xy.y+.24-u.hat.w,1.7);
    float3 ray = float3(0,0,-1);
    origin.xy = turn(origin.xy,-u.rotation.y);
    origin.yz = turn(origin.yz,-u.rotation.z);
    ray.yz = turn(ray.yz,-u.rotation.z);
    origin.xz = turn(origin.xz,u.rotation.x);
    ray.xz = turn(ray.xz,u.rotation.x);
    float3 scale = float3(rsqrt(u.rotation.w),u.rotation.w,1);
    origin /= scale;
    ray /= scale;
    // Blend premultiplied samples so the frames and their shadows fade together.
    float removal = saturate(u.shades.y);
    float4 color = traceCaret(origin,ray,scale,px,u,removal < 1);
    if (removal > 0 && removal < 1) {
        color = mix(color,traceCaret(origin,ray,scale,px,u,false),removal);
    }
    out[pixel.y*size.x+pixel.x] = uchar4(color*255+.5);
}
