"""生成行星、星云底片和八舰图集。仅依赖 Pillow，不需要模型或网络。"""
from pathlib import Path
from math import sin, cos, sqrt, exp, pi, atan2, asin
from random import Random
from PIL import Image, ImageDraw, ImageFilter, ImageOps, ImageChops

OUT = Path(__file__).resolve().parents[1] / "assets" / "voyage"
OUT.mkdir(exist_ok=True)
R = Random(91357)


def noise(size, cells):
    a = Image.new("L", cells)
    a.putdata([R.randrange(256) for _ in range(cells[0]*cells[1])])
    return a.resize(size, Image.Resampling.BICUBIC)


def field(size):
    layers = [noise(size, (i * 2, i)) for i in (4, 8, 18, 40, 96)]
    a = layers[0]
    for b, w in zip(layers[1:], (.48, .30, .20, .12)):
        a = Image.blend(a, b, w)
    return a


def nebula():
    w,h = 1400,740
    n = field((w,h)).load()
    out = Image.new("RGB",(w,h))
    px=out.load()
    for y in range(h):
        for x in range(w):
            f=n[x,y]/255
            ridge=(y/h-.74+.55*x/w+.10*sin(7*x/w+4*f))
            density=exp(-ridge*ridge*18)*max(0,(f-.28)*2.6)**1.8
            vein=exp(-abs(ridge+.07*sin(13*f+6*x/w))*19)*max(0,(f-.32)*2)
            warm=(x/w)**2
            px[x,y]=tuple(min(255,int(a+b*density+c*vein)) for a,b,c in
                          [(6,14+50*warm,13+27*warm),(13,36,19),(26,49-23*warm,20)])
    d=ImageDraw.Draw(out)
    glow=Image.new("RGB",(w,h)); g=ImageDraw.Draw(glow)
    for i in range(1550):
        x,y=R.randrange(w),R.randrange(h)
        v=int(40+160*R.random()**3)
        col=(int(v*.90),v,min(255,v+19))
        d.point((x,y),fill=col)
        if i<50:
            d.ellipse((x-1,y-1,x+1,y+1),fill=col)
        if i<12:
            d.line((x-5,y,x+5,y),fill=col,width=1)
            d.line((x,y-3,x,y+3),fill=col,width=1)
            g.ellipse((x-6,y-6,x+6,y+6),fill=(70,110,148))
    ImageChops.add(out,glow.filter(ImageFilter.GaussianBlur(5))).save(OUT/"rift.jpg",quality=94)


def planet():
    size=624; radius=274
    tex=field((1100,600)).load()
    clouds=field((1000,500)).load()
    out=Image.new("RGBA",(size,size)); p=out.load()
    for y in range(size):
        for x in range(size):
            u,v=(x-size/2)/radius,(size/2-y)/radius
            rr=u*u+v*v
            if rr>1:
                halo=exp(-42*(sqrt(rr)-1))*max(.08,.55-.37*u+.26*v)
                p[x,y]=(85,197,227,int(155*halo))
                continue
            z=sqrt(1-rr); lat=asin(v); lon=atan2(u,z)
            a=int((lon/pi+.5)*700+80); b=int((.5-lat/pi)*590)
            t=tex[a%1100,b]/255
            elev=t+.038*sin(10*lat+2*sin(7*lon))-.48
            land=elev>0
            base=(85+130*elev,119+90*elev,102+55*elev) if land else (12,51+22*exp(28*elev),82+26*exp(28*elev))
            if abs(elev)<.014:base=(100,151,136)
            c=clouds[(a+int(52*sin(lat*8+lon*3)))%1000,(b+int(18*sin(lon*9+lat*4)))%500]/255
            cloud=min(.94,max(0,(c-.50)*5.8))**1.2
            light=max(0,-.77*u+.47*v+.34*z)
            rim=(1-z)**3*(.2+.8*light)
            lights=(not land and -.019<elev<0 and light<.08 and R.random()<.11)
            p[x,y]=tuple(min(255,int((base[k]*(1-cloud)+[218,232,228][k]*cloud)*(.10+1.05*light)+[40,145,180][k]*rim+[4,10,22][k]+([190,123,52][k] if lights else 0))) for k in range(3))+(255,)
    out.save(OUT/"haven.png")


def hulls():
    atlas=Image.new("RGBA",(256*4,192*2))
    trims=["#ee8064","#56d5c2","#fac169","#ac99f5","#df6b83","#77d5b1","#89c6ff","#db91e9"]
    for i in range(8):
        im=Image.new("RGBA",(256,192)); d=ImageDraw.Draw(im)
        # 每级舰体共享制造语言，但翼展、发动机和炮管布局各不相同。
        wing=[56,73,40,68,61,76,64,48][i]; sweep=[-33,-68,5,-40,-20,-75,0,-58][i]
        nose=[103,75,112,70,85,90,71,107][i]; trim=trims[i]
        def poly(pts,color,side=1):
            d.polygon([(128+x,96+side*y) for x,y in pts],fill=color)
        for side in [-1,1]:
            for pts,col in [
                ([(-74,9),(14,9),(35,20),(sweep+27,wing),(sweep-13,wing+2),(-66,26)],"#15242e"),
                ([(-67,14),(23,16),(sweep+22,wing-3),(sweep-7,wing-1)],"#74878b"),
                ([(22,16),(sweep+22,wing-3),(sweep+7,wing-4),(-15,23)],"#d4d8c6"),
                ([(-23,22),(0,18),(sweep+10,wing-4),(sweep-2,wing-4)],trim),
                ([(-77,18),(-4,17),(10,24),(-9,32),(-80,32)],"#273944"),
                ([(-71,18),(-1,19),(7,23),(-67,24)],"#c7c9b7"),
                ([(-78,22),(-68,22),(-68,29),(-78,30)],"#8aecf4")]:
                poly(pts,col,side)
            for k in range(4):poly([(-57+k*8,25),(-53+k*8,25),(-57+k*8,30),(-61+k*8,30)],"#172831",side)
            if i in [2,4,6]:poly([(-10,32),(74,30),(88,33),(0,38)],"#b1babb",side)
        poly([(-79,-14),(-37,-26),(32,-18),(nose,0),(31,18),(-38,25),(-79,14)],"#13252d")
        poly([(-69,-12),(-36,-21),(32,-14),(nose-5,0),(19,7),(-63,5)],"#dddccd")
        poly([(-64,5),(22,2),(nose-5,0),(26,15),(-37,20),(-66,12)],"#859897")
        poly([(-35,-10),(3,-13),(38,-3),(14,5),(-30,4)],"#354e57")
        poly([(-10,-10),(5,-10),(29,-4),(12,0),(-16,-1)],"#53aabe")
        poly([(-10,-10),(5,-10),(19,-6),(-13,-5)],"#a0efeb")
        for k in range(3):poly([(-58+k*7,-11),(-54+k*7,-11),(-57+k*7,-2),(-61+k*7,-2)],trim)
        atlas.paste(im,((i%4)*256,(i//4)*192))
    atlas.save(OUT/"fleet.png")


if __name__=="__main__":
    nebula()
    planet()
    hulls()
