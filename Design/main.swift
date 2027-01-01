import AppKit
typealias F=Double; typealias V=(F,F,F)
func cl(_ x:F,_ a:F=0,_ b:F=1)->F{min(b,max(a,x))}
func ss(_ a:F,_ b:F,_ x:F)->F{let t=cl((x-a)/(b-a));return t*t*(3-2*t)}
func mx(_ a:V,_ b:V,_ k:F)->V{(a.0+(b.0-a.0)*k,a.1+(b.1-a.1)*k,a.2+(b.2-a.2)*k)}
func mul(_ a:V,_ b:V)->V{(a.0*b.0,a.1*b.1,a.2*b.2)}
func add(_ a:V,_ b:V,_ k:F)->V{(a.0+b.0*k,a.1+b.1*k,a.2+b.2*k)}
func lin(_ x:F)->F{pow(x,2.2)};func gam(_ x:F)->F{pow(cl(x),1/2.2)}
let N=1024

let gp = KitMark.path
// Flatten the same outline used by the menu bar and the popover.
var P: [(F,F)] = []
gp.applyWithBlock { element in
    let p = element.pointee.points
    switch element.pointee.type {
    case .moveToPoint, .addLineToPoint: P.append((p[0].x,p[0].y))
    case .addCurveToPoint:
        let start = P.last!
        for step in 1...30 {
            let t = F(step) / 30, u = 1 - t
            let a = u*u*u, b = 3*u*u*t, c = 3*u*t*t, d = t*t*t
            let x = start.0*a + p[0].x*b + p[1].x*c + p[2].x*d
            let y = start.1*a + p[0].y*b + p[1].y*c + p[2].y*d
            P.append((x,y))
        }
    default: break
    }
}
var SD=[F](repeating:0,count:N*N)
SD.withUnsafeMutableBufferPointer{q in let q=q;DispatchQueue.concurrentPerform(iterations:N){y in for x in 0..<N{let X=F(x)+0.5,Y=F(y)+0.5;var best=1e18;var ins=false;var j=P.count-1
 for i in 0..<P.count{let a=P[j],b=P[i],ex=b.0-a.0,ey=b.1-a.1,l=ex*ex+ey*ey,t=l>0 ? cl(((X-a.0)*ex+(Y-a.1)*ey)/l):0,dx=X-a.0-ex*t,dy=Y-a.1-ey*t;best=min(best,dx*dx+dy*dy);if (b.1>Y) != (a.1>Y),X<(a.0-b.0)*(Y-b.1)/(a.1-b.1)+b.0{ins.toggle()};j=i}
 q[y*N+x]=ins ? best.squareRoot(): -best.squareRoot()}}}
func blur(_ a:[F],_ s:F)->[F]{let r=Int(s*3);let w=(-r...r).map{exp(-F($0*$0)/(2*s*s))};let t=w.reduce(0,+);var o=a,p=a
 a.withUnsafeBufferPointer{A in o.withUnsafeMutableBufferPointer{O in let O=O;DispatchQueue.concurrentPerform(iterations:N){y in for x in 0..<N{var v=0.0;for k in -r...r{v+=A[y*N+min(N-1,max(0,x+k))]*w[k+r]};O[y*N+x]=v/t}}}}
 o.withUnsafeBufferPointer{A in p.withUnsafeMutableBufferPointer{O in let O=O;DispatchQueue.concurrentPerform(iterations:N){y in for x in 0..<N{var v=0.0;for k in -r...r{v+=A[min(N-1,max(0,y+k))*N+x]*w[k+r]};O[y*N+x]=v/t}}}}
 return p}
let M=SD.map{ss(-1,1,$0)}

func sample(_ a:[V],_ x:F,_ y:F)->V{let X=cl(x,0,F(N)-1.001),Y=cl(y,0,F(N)-1.001);let i=Int(X),j=Int(Y),f=X-F(i),g=Y-F(j);return mx(mx(a[j*N+i],a[j*N+i+1],f),mx(a[(j+1)*N+i],a[(j+1)*N+i+1],f),g)}


func hx(_ h:Int)->V{(F(h>>16&255)/255,F(h>>8&255)/255,F(h&255)/255)}   // gamma 值

// Sage, brushed by light from above the top-left edge.
func backdrop(_ i: Int, night: Bool) -> V {
    let x = F(i % N), y = F(i / N)
    let radius = hypot(x + 18, y + 28) / 1280
    let mist = night ? hx(0x385D4D) : hx(0xB9D1C4)
    let mid = night ? hx(0x1C332A) : hx(0x66937f)
    let deep = night ? hx(0x0E1915) : hx(0x2B5549)
    var v = mx(mist,mid,ss(0.04,0.49,radius))
    v = mx(v,deep,ss(0.35,1.02,radius))
    let reflection = exp(-pow((x-708)/154,2) - pow((y-916)/41,2))
    v = mx(v, night ? hx(0x91A58A) : hx(0xDEFFDF), reflection * (night ? 0.27 : 0.53))
    return (lin(v.0),lin(v.1),lin(v.2))
}
var NX=[F](repeating:0,count:N*N),NY=NX
let Sm=blur(SD.map{cl($0,-60,97)},13)
for y in 0..<N{for x in 0..<N{let gx=Sm[y*N+min(N-1,x+1)]-Sm[y*N+max(0,x-1)],gy=Sm[min(N-1,y+1)*N+x]-Sm[max(0,y-1)*N+x],l=max(1e-6,(gx*gx+gy*gy).squareRoot());NX[y*N+x] = -gx/l;NY[y*N+x] = -gy/l}}
let sh1=blur(M,20),sh2=blur(M,6)

for night in [false,true] {
 let bg=(0..<(N*N)).map { backdrop($0, night:night) }
 let T=hx(night ? 0xEDE8CF : 0xFFFCE9)
 let a0=night ? 0.73:0.66, a1=night ? 0.545:0.50
 let sw=0.12, rm=1.0
 // 玻璃后面的内容：糊一点点
 let bb:[V]={let a=blur(bg.map{$0.0},5),b=blur(bg.map{$0.1},5),c=blur(bg.map{$0.2},5);return (0..<N*N).map{(a[$0],b[$0],c[$0])}}()
 let r=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:N,pixelsHigh:N,bitsPerSample:8,samplesPerPixel:3,hasAlpha:false,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:N*3,bitsPerPixel:24)!
 let p=r.bitmapData!
 DispatchQueue.concurrentPerform(iterations:N){y in for x in 0..<N{let i=y*N+x,d=SD[i]
  // 影子：只往下
  func S(_ a:[F],_ dy:Int)->F{y-dy>=0 ? a[(y-dy)*N+x]:a[x]}
  let s=0.30*S(sh1,18)+0.16*S(sh2,5)
  let b0=bg[i];let k=1-s;var out:V=(b0.0*k,b0.1*k,b0.2*k)
  let cov=ss(-0.8,0.8,d)
  if cov>0{let dd=max(0,d),nx=NX[i],ny=NY[i]
   // 平面玻璃，只有边缘 64 内弯折：把外面的光（左上光、脚下亮斑）弯进来
   let u=1-cl(dd/96);let D=150*u*u
   func sp(_ f:F)->V{sample(bb,F(x)+nx*D*f,F(y)+ny*D*f)}
   let ra=sp(0.95),rb=sp(1.0),rc=sp(1.06)
   var q:V=(gam(ra.0),gam(rb.1),gam(rc.2))
   // 折进来的光比原处亮才提亮（聚光）
   let g0=(gam(bb[i].0),gam(bb[i].1),gam(bb[i].2));func L(_ v:V)->F{0.3*v.0+0.6*v.1+0.1*v.2}
   let gk = 0.75, gain = cl(L(q)-L(g0),-0.10,0.5)
   q=(q.0*1.06+gain*gk,q.1*1.06+gain*gk,q.2*1.06+gain*gk)
   // 离左上光越远，光越少
   let t=ss(0.05,1.0,(F(x)*0.45+F(y)*0.89)/1180)
   let a=a0+(a1-a0)*t
   // 远光处的玻璃带一点背景自己的颜色，不发灰
   let mq=max(q.0,max(q.1,q.2),0.02)
   let vivid:V=(q.0/mq,q.1/mq,q.2/mq)
   let Tt=mx(T,vivid,(night ? 0.16 : 0.22)*t)
   let mxc=mx(q,Tt,a);let scr:V=(q.0+Tt.0*a*(1-q.0),q.1+Tt.1*a*(1-q.1),q.2+Tt.2*a*(1-q.2))
   var c=mx(mxc,scr,0.55)
   let lc=L(c);let sat=1.16
   c=(lc+(c.0-lc)*sat,lc+(c.1-lc)*sat,lc+(c.2-lc)*sat)
   // 斜扫光
   let sx=((F(x)-500)*0.86-(F(y)-450)*0.51)/165
   let sheen=exp(-sx*sx*3.2)*sw*(1-0.25*t)
   c=mx(c,(1,1,1),sheen)
   // 玻璃厚度：右下内缘略暗，边上收一道亮
   let w=cl(nx*(-0.45)+ny*(-0.89),-1,1)      // 朝光 +1，背光 -1
   let side=cl(-nx)                          // 左边
   let inn=ss(1.5,5,dd)*(1-ss(6,26,dd))
   c=mx(c,(T.0*0.35,T.1*0.35,T.2*0.35),inn*0.10*cl(-w+0.15))
   let hl=cl(max(w,0)+0.55*side*(1-F(y)/900));let rimL=0.22+0.78*pow(hl,0.8),rimD=cl(-w)*0.34
   let rimK=(w>0 ? rimL:0.22+rimD*(1-0.4*t))*rm*(1-0.35*t)
   c=mx(c,(T.0*0.3,T.1*0.3,T.2*0.3),0.12*ss(3,5,dd)*(1-ss(5.5,12,dd))*(1-0.4*cl(w)))
   let line=ss(-0.2,1.2,dd)*(1-ss(2.2,4.2,dd))
   c=mx(c,(1,1,1),line*rimK*0.9)
   c=mx(c,(1,1,1),cl(w)*0.14*(1-ss(0,26,dd)))

   // Flat facets along the two diagonal cuts. Light travels from the upper left.
   let X=F(x)+0.5, Y=F(y)+0.5
   let cut = ss(385.3,386.7,X)
   let fold = 440.0 + (X-386.0)*62.0/173.0
   let leg = ss(fold-0.8,fold+0.8,Y)
   let slope = 571.0 - (X-386.0)*69.0/173.0
   let crossing = (1-ss(slope-0.6,slope+0.6,Y))*leg
   let light = cl((X-386.0)/468)
   let top = mx(c,(1,1,0.95),0.10+0.13*light)
   let base = mx(c,(0.11,0.31,0.24),0.33*(1-light))
   var plane = mx(top,base,leg)
   plane = mx(plane,(0.12,0.28,0.22),0.19*crossing)
   plane = mx(plane,(1,1,0.97),0.20*exp(-pow((Y-fold)/1.65,2))*(1-ss(535,560,X)))
   c=mx(c,plane,cut)
   c=mx(c,(1,1,0.98),0.26*exp(-pow((X-385)/2.1,2)))
   // Confine the extra glints to the bevel. Keep the broad faces and the fold intact.
   if dd < 27 {
       let edge = 1-ss(14,27,dd)
       let spec = exp(-pow((X + 0.53*Y - 391)/105,2)) + exp(-pow((X + 0.53*Y - 1165)/110,2))
       let skim = exp(-pow((dd-2.9)/2.25,2))
       let inner = exp(-pow((dd-12.5)/6.8,2))
       let bottomLight = exp(-pow((X-725)/110,2))*ss(735,840,Y)
       c=mx(c,(0.21,0.37,0.31),edge*0.065*exp(-pow((dd-7.2)/3.5,2)))
       c=mx(c,(1,1,0.98),edge*cl(skim*(0.12+0.40*spec+0.14*cl(w))))
       c=mx(c,(0.91,1,0.95),edge*inner*(0.16*spec + 0.25*bottomLight))
   }
   if night {
       let falloff = ss(210,720,Y)
       c = mx(c, (0.30,0.38,0.32), 0.12*falloff)
       let upper = exp(-pow((X-246)/145,2)-pow((Y-174)/135,2))
       c=mx(c,(0.98,0.96,0.84),0.37*upper)
   }
   out=mx(out,(lin(cl(c.0)),lin(cl(c.1)),lin(cl(c.2))),cov)}
  p[i*3]=UInt8(gam(out.0)*255);p[i*3+1]=UInt8(gam(out.1)*255);p[i*3+2]=UInt8(gam(out.2)*255)}}

 let asset = "KeyKit" + (night ? "-dark" : "-light")
 try r.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"Sources/AppIcon.icon/Assets/"+asset+".png"))
}
// also write svg of glyph (white) next to out if requested via env
if let sv=ProcessInfo.processInfo.environment["SVG_OUT"] {
  var d=""; gp.applyWithBlock{ e in let p=e.pointee.points
    switch e.pointee.type { case .moveToPoint: d+=String(format:"M%.1f %.1f",p[0].x,p[0].y)
    case .addLineToPoint: d+=String(format:"L%.1f %.1f",p[0].x,p[0].y)
    case .addQuadCurveToPoint: d+=String(format:"Q%.1f %.1f %.1f %.1f",p[0].x,p[0].y,p[1].x,p[1].y)
    case .addCurveToPoint: d+=String(format:"C%.1f %.1f %.1f %.1f %.1f %.1f",p[0].x,p[0].y,p[1].x,p[1].y,p[2].x,p[2].y)
    case .closeSubpath: d+="Z"; @unknown default: break } }
  try! "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"1024\" height=\"1024\" viewBox=\"0 0 1024 1024\">\n  <path d=\"\(d)\" fill=\"#FFFFFF\"/>\n</svg>\n".write(toFile:sv,atomically:true,encoding:.utf8)
}
