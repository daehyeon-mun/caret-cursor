#include <metal_stdlib>
using namespace metal;

// All points are in the toy's local frame. Y is up, Z faces the camera.
struct Pose {
    float4 rotation; // yaw, bank, pitch, height scale
    float4 gait;     // forward stride, left lift, right lift, spread
    float4 face;     // eye style, mouth style, blush, glasses lift
    float4 hat;      // type, flop, bounce, vertical offset of the whole toy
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

float2 toy(float3 p, constant Pose &u) {
    float x = .542+u.gait.w;
    float left = limb(p,float3(-x,-.51+u.gait.y,u.gait.x));
    float right = limb(p,float3(x,-.51+u.gait.z,-u.gait.x));
    float d = join(left,right,.155);
    if (p.z < 0 && abs(u.gait.x)<.001) {
        float3 cheek = float3(abs(p.x)-.181,(p.y+.214)*1.07,(p.z+.268)*1.13);
        d = join(d,length(cheek)-.218,.064);
    }
    float2 hit = float2(d,1);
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

float sdBox(float2 p, float2 b) {
    float2 d = abs(p)-b;
    return min(max(d.x,d.y),0.f)+length(max(d,0.f));
}

float capsule(float2 p,float2 a,float2 b) {
    float2 v=b-a;
    return length(p-a-v*saturate(dot(p-a,v)/dot(v,v)));
}

float ink(float d, float aa) { return 1-smoothstep(-aa,aa,d); }

float3 paint(float3 p, float3 n, float id, float aa, constant Pose &u) {
    constexpr float3 sky(.733,.867,1), blue(.015,.395,.898), navy(.004,.176,.489);
    constexpr float3 pink(1,.37,.48), white(1,.99,1);
    if (id == 2) return u.hat.x < 1.5 ? white : float3(1,.63,.06);
    if (id == 3) return u.hat.x < 1.5 ? float3(.99,.028,.127) : float3(1,.76,.105);
    if (id == 4) return float3(1,.38,.12);
    float3 color = mix(blue,sky,smoothstep(.68-aa,.68+aa,abs(n.z)));
    if (p.z < 0) {
        if (abs(u.gait.x) >= .001) return color;
        // Keep the blue piping on the outer edge, even over the rounded back.
        float3 back = float3(abs(p.x),p.y,0);
        float border = join(limb(back,float3(.542,-.51,0)),limb(back,float3(-.542,-.51,0)),.155);
        return mix(blue,sky,ink(border+.087,aa));
    }
    float2 f = p.xy;
    f.y += .078;
    float2 eye = float2(abs(f.x)-.204,f.y-.202-u.face.w);
    float blush = length(float2((abs(f.x)-.37)*.62,f.y-.038));
    color = mix(color,pink,u.face.z*ink(blush-.05,aa));
    float lens = sdBox(eye,float2(.073,.049))-.091;
    float frame = min(lens,sdBox(float2(f.x,f.y-.246-u.face.w),float2(.475,.032)));
    color = mix(color, mix(navy,blue,saturate(.75+eye.y*2)), ink(frame,aa));
    float glint = capsule(float2(f.x<0 ? -eye.x : eye.x,eye.y),float2(-.066,-.052),float2(-.032,.063))-.034;
    int eyes = int(u.face.x);
    if (eyes == 1 || (eyes == 2 && f.x>0)) {
        glint = capsule(float2(abs(eye.x),eye.y),float2(0,.027),float2(.064,-.018))-.02;
    } else if (eyes == 3) {
        glint = capsule(eye,float2(-.06,0),float2(.06,0))-.018;
    } else if (eyes == 4) {
        glint = capsule(abs(eye),float2(.0),float2(.052))-.021;
    } else if (eyes == 5) {
        float2 h=float2(abs(eye.x),eye.y);
        glint = min(length(h-float2(.036,.025))-.046,capsule(h,float2(.039,.008),float2(0,-.04))-.031);
    }
    color = mix(color,eyes==5 ? float3(1,.48,.63) : white,ink(glint,aa));
    float2 m=f+float2(0,.106);
    float mouth = capsule(float2(abs(m.x),m.y),float2(0),float2(.11,0))-.025;
    int expression = int(u.face.y);
    if (expression == 0) {
        float2 a=float2(abs(m.x),m.y-.21);
        float2 v=normalize(float2(.83,-.56));
        mouth = length(a-.21*(a.x*(-v.y) > -a.y*v.x ? v : normalize(a)))-.039;
    } else if (expression == 1) {
        mouth = max(length(m*float2(.83,1))-.135,m.y-.028);
    } else if (expression == 2) {
        mouth = length(m*float2(1.14,1))-.068;
    } else if (expression == 3) {
        mouth = max(abs(m.x)-.136,abs(m.y-.024*cos(43*m.x))-.02);
    }
    color = mix(color,navy,ink(mouth,aa));
    if (expression == 1) color = mix(color,pink,ink(max(mouth+.014,length(m-float2(.015,-.142))-.084),aa));
    return color;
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
    float t = .27;
    float2 hit;
    float3 p;
    uint idx = pixel.y*size.x+pixel.x;
    out[idx] = 0;
    for (int i=0; i<88; i++) {
        p = origin+t*ray;
        hit = toy(p,u);
        if (hit.x < max(.0008f,px*.17f)) break;
        t += hit.x*.78;
        if (t>3.15) return;
    }
    if (hit.x > max(.0015f,px*.3f)) return;
    float2 e = float2(.002,0);
    float3 n = normalize(float3(toy(p+e.xyy,u).x-toy(p-e.xyy,u).x,
        toy(p+e.yxy,u).x-toy(p-e.yxy,u).x,toy(p+e.yyx,u).x-toy(p-e.yyx,u).x));
    float3 albedo = paint(p,n,hit.y,px*.69,u);
    float occ = saturate((.12-toy(p+n*.12,u).x)*3.5 + (.31-toy(p+n*.31,u).x)*.68);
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
    out[idx] = uchar4(uchar3(saturate(rgb)*255+.5),255);
}
