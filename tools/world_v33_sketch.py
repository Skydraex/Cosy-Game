import numpy as np, math, random
from PIL import Image, ImageDraw, ImageFont
rng=np.random.default_rng(33); random.seed(33)
G=2.0; HALF=400; n=int(2*HALF/G)
xs=(np.arange(n)+0.5)*G-HALF; X,Z=np.meshgrid(xs,xs); R=np.hypot(X,Z)
def seg_d(pts,X,Z):
    best=np.full(X.shape,np.inf)
    for (ax,az),(bx,bz) in zip(pts[:-1],pts[1:]):
        dx,dz=bx-ax,bz-az; l2=dx*dx+dz*dz
        t=np.clip(((X-ax)*dx+(Z-az)*dz)/l2,0,1); best=np.minimum(best,np.hypot(X-ax-dx*t,Z-az-dz*t))
    return best
# ---------------- geography
VILLAGE_R=100
BANDS={"North ridge 32 m":[(-150,-332),(-60,-302),(40,-330),(140,-322)],"West bluffs 25 m":[(-345,165),(-340,120),(-350,40),(-332,-60)],
 "East crags 20 m":[(170,-262),(230,-292),(300,-252)],"East escarpment 36 m":[(330,232),(342,140),(360,60),(342,-40)]}
OUTCROPS=[(-125,-95,12),(150,-45,10),(-70,175,9),(120,235,11),(-255,-150,13),(265,-125,14),(-205,65,10),(55,-175,11),(300,250,9),(-300,-260,12),(200,40,8),(-150,300,10),(0,-140,9),(-150,-25,8),(115,115,8),(-115,130,7)]
BOULDERS=[(-60,-130,18),(-120,-245,30),(175,95,26),(-310,300,24),(40,330,22)]
LAKE=(-238,228,60)
RIVER=[(-200,240),(-77,270),(-8,300),(122,304),(260,330),(390,365)]
GORGE=[(-50,285),(40,302)]     # river gorge, 15 m walls; high stone bridge at (-8,300)
STREAMS=[[(30,-305),(10,-250),(-40,-185)],[(-330,20),(-270,0),(-220,-20)],[(335,110),(290,170),(240,230),(200,300)],
 [(-40,-185),(-110,-130),(-197,-77)],[(185,-70),(140,-10),(120,40)],[(97,138),(60,200),(30,295)]]
PONDS=[(-197,-77,8),(97,138,6),(233,221,7),(-40,-185,9),(185,-70,7),(-120,-300,6),(300,-160,7),(-280,120,6)]
ROADS=[[(-24,5),(-71,10),(-114,12),(-151,15),(-169,42),(-178,83),(-178,121),(-200,179)],[(-1,24),(-9,67),(-11,109),(-12,151),(-7,193),(-8,300),(5,360)],
 [(-17,-18),(-71,-81),(-104,-123),(-139,-165),(-163,-198),(-150,-320)],[(17,-18),(87,-81),(137,-118),(182,-158),(170,-262)],[(25,6),(92,47),(134,96),(175,149),(205,200),(330,232)]]
LOOP=[(260*math.cos(a),260*math.sin(a)) for a in np.linspace(0,2*math.pi,49)]   # outer bridle loop for mounts
POIS=[((-95,25),"Home Gate"),((70,52),"Stables 35x25"),((-8,300),"High bridge + overlook (gorge 15 m)"),((-295,221),"Waterfall, top lookout"),
 ((40,-325),"Hilltop folly 32 m (perch)"),((352,60),"Escarpment lookout 36 m (perch)"),((-345,40),"Cliffside bench 25 m"),((265,-125),"Ruined watchtower 25 m"),
 ((-217,-249),"Hidden glade + tunnel"),((-150,330),"Starfall hill ruin ring"),((-130,-150),"Old mill on the stream"),((150,-45),"Roadside shrine"),((230,-287),"Crags perch 18 m")]
PERCH=[((40,-325),32,(0,0)),((352,60),36,(0,0)),((-345,40),25,(-240,60)),((230,-287),18,(212,-183)),((-295,221),14,(-238,228)),((-8,300),15,(-8,200))]
# ---------------- fields
cliff=np.full(X.shape,np.inf)
for p in BANDS.values(): cliff=np.minimum(cliff,seg_d(p,X,Z))
outc=np.full(X.shape,np.inf); outr=np.zeros(X.shape)
for x,z,r in OUTCROPS:
    d=np.hypot(X-x,Z-z)-r; m=d<outc; outc[m]=d[m]
bould=np.zeros(X.shape,bool)
for x,z,r in BOULDERS: bould|=np.hypot(X-x,Z-z)<r
river=seg_d(RIVER,X,Z); gorge=seg_d(GORGE,X,Z)
stream=np.full(X.shape,np.inf)
for s in STREAMS: stream=np.minimum(stream,seg_d(s,X,Z))
pond=np.full(X.shape,np.inf)
for x,z,r in PONDS: pond=np.minimum(pond,np.hypot(X-x,Z-z)-r)
lake=np.hypot(X-LAKE[0],Z-LAKE[1])-LAKE[2]
falls=np.hypot(X+295,Z-221)
water=(lake<0)|(river<6)|(stream<1.5)|(pond<0)
wdist=np.minimum.reduce([lake,river-6,stream-1.5,pond])
road=np.full(X.shape,np.inf)
for r_ in ROADS+[LOOP]: road=np.minimum(road,seg_d(r_,X,Z))
poi=np.full(X.shape,np.inf)
for (x,z),_ in POIS: poi=np.minimum(poi,np.hypot(X-x,Z-z))
on_cliff=cliff<17; crest=cliff<8
land=(np.abs(X)<388)&(np.abs(Z)<388)&(~water)&(wdist>2)&(road>4)&(R>VILLAGE_R)&(poi>14)
# gentle landscape character (no zones): damp SW lowland, rocky N highland, sunny SE slopes
damp=np.clip(1-np.hypot(X+200,Z-200)/330,0,1); rocky=np.clip((-Z-60)/300,0,1); sunny=np.clip(1-np.hypot(X-220,Z-120)/330,0,1)
# ---------------- samplers
def sample(weight,count,mind,cap_frac=0.15,others=None):
    w=np.where(land,weight,0).ravel().astype(float); 
    if w.sum()<=0: return []
    p=w/w.sum(); cells={}; cap=max(1,int(cap_frac*count)); out=[]; tries=0
    idx=rng.choice(w.size,size=count*60,p=p)
    for k in idx:
        if len(out)>=count: break
        x=X.ravel()[k]+rng.uniform(-1,1); z=Z.ravel()[k]+rng.uniform(-1,1)
        c=(int((x+HALF)//100),int((z+HALF)//100))
        if cells.get(c,0)>=cap: continue
        if any((x-a)**2+(z-b)**2<mind*mind for a,b,_ in out): continue
        if others and any((x-a)**2+(z-b)**2<36 for a,b,_ in others): continue
        out.append((x,z,c)); cells[c]=cells.get(c,0)+1
    return out
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
far=lambda r0,r1: ss(r0,r1,R)
# trees: groves everywhere (blob noise) + lone trees + path/stream edges; never on cliff faces/crests or glide lanes
grove=np.zeros(X.shape)
for _ in range(80):
    gx,gz=rng.uniform(-380,380,2); gr=rng.uniform(14,34)
    if math.hypot(gx,gz)<VILLAGE_R+10: continue
    grove+=np.exp(-((X-gx)**2+(Z-gz)**2)/(2*gr*gr))
glide=np.zeros(X.shape,bool)
for (px,pz),h,(tx,tz) in PERCH:
    d=np.array([tx-px,tz-pz],float); d/=np.linalg.norm(d); t=(X-px)*d[0]+(Z-pz)*d[1]; s=np.abs(-(X-px)*d[1]+(Z-pz)*d[0])
    glide|=(t>-6)&(t<45)&(s<8+t*0.15)
treew=(0.07+np.clip(grove,0,1.2)+0.35*((stream<14)&(stream>4))+0.25*((road<12)&(road>5)))*(1+0.35*damp)*(~on_cliff)*(~glide)*(~bould)
TREES={"birch (T1)":(45,treew*(1-0.6*far(250,380))),"oak (T1-2)":(35,treew),"maple (T2)":(22,treew*far(130,200)),"elder (T3)":(12,treew*far(190,260)),
 "starwood (T4)":(6,treew*far(250,320)+ (np.hypot(X+217,Z+249)<14)*3)}
foot=(cliff>12)&(cliff<24)       # foot of cliff faces (valley side and ends)
ledge=(cliff>8)&(cliff<14)       # cliff ledges (climb to reach)
outring=(outc>-2)&(outc<5)
bank=((river>6)&(river<14))|((stream>1.5)&(stream<7)&(cliff<120))
gorgew=(gorge<16)&(river>6)
rockw_low=0.5*foot+3.5*outring+1.6*bould+0.8*bank+1.0*((falls<30)&(falls>8))+0.3*rocky*outring
near=1+2.0*(1-far(130,260))
ROCKS={"stone (T1)":(30,rockw_low*near),"copper (T1)":(25,rockw_low*near*(1-0.5*far(280,380))),
 "iron (T2)":(17,(1.2*foot+1.4*outring+1.2*gorgew+0.6*bould)*far(170,230)),
 "gold (T3)":(9,(2.0*ledge+1.6*gorgew+0.8*crest+0.6*outring*far(250,300))*far(220,280)),
 "crystal (T3)":(7,(2.0*ledge+2.5*((falls<22)&(falls>6))+0.8*crest)*far(200,260)),
 "starstone (T4)":(4,(2.5*crest+1.5*ledge)*far(290,330))}
# rock/ore are allowed on cliffs (unlike trees): reopen cliff cells inside land
landc=land.copy()
FOR=np.zeros(X.shape)
for _ in range(60):
    gx,gz=rng.uniform(-380,380,2)
    if math.hypot(gx,gz)<VILLAGE_R+5: continue
    FOR+=(np.hypot(X-gx,Z-gz)<rng.uniform(8,15))
forw=np.clip(FOR,0,1)*(~on_cliff)*(~bould)*(1+0.3*sunny)
FORAGE={"forage + flower patches":(150,forw)}
fishw=np.zeros(X.shape)
fishw+= ((lake>1)&(lake<5))*1.0+((river>6)&(river<10))*1.0+((stream>1.5)&(stream<4))*0.8+((pond>0.5)&(pond<4))*1.6
FISH={"fishing spots":(44,fishw)}
res={}; allpts=[]
for grp,(d,mind) in [("trees",(TREES,14)),("rocks",(ROCKS,10)),("forage",(FORAGE,9)),("fish",(FISH,22))]:
    res[grp]={}
    for k,(cnt,w) in d.items():
        pts=sample(w,cnt,mind,others=allpts); res[grp][k]=pts; allpts+=pts
# ---------------- stats
def share(pts):
    from collections import Counter
    if not pts: return 0,0
    c=Counter(p[2] for p in pts); return max(c.values())/len(pts), len(c)
lines=[]
for grp in res:
    tot=[p for v in res[grp].values() for p in v]; s,nc=share(tot)
    lines.append("%-16s %4d  cells %2d  max %4.1f%%"%(grp.upper(),len(tot),nc,100*s))
    for k,v in res[grp].items():
        s,nc=share(v); md=np.median([math.hypot(a,b) for a,b,_ in v]) if v else 0
        lines.append("  %-14s %4d  cells %2d  max %4.1f%%  med %3.0f m"%(k[:14],len(v),nc,100*s,md))
print("\n".join(lines)); open('/tmp/v33/stats.txt','w').write("\n".join(lines))
np.save('/tmp/v33/res.npy',np.array([res],dtype=object),allow_pickle=True)
# ---------------- drawing
S=1.1; W=int(800*S); M=30
def P(x,z): return (M+(x+HALF)*S, M+(z+HALF)*S)
try: F=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",13); FB=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",17); FS=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",11)
except: F=FB=FS=ImageFont.load_default()
def base(img,full=True):
    # landscape character tint (gentle, no zones)
    g=np.zeros((n,n,3)); g[...]=[198,214,160]
    g+=damp[...,None]*np.array([-18,-4,4])+rocky[...,None]*np.array([-6,-12,-8])+sunny[...,None]*np.array([14,8,-14])
    g[on_cliff]=[150,118,92]; g[crest]=[176,150,118]; g[outc<0]=[160,140,120]; g[bould]=g[bould]*0.85+np.array([150,140,130])*0.15
    g[water]=[120,176,214]
    g[R<VILLAGE_R]=[238,216,174]
    im=Image.fromarray(np.clip(g,0,255).astype(np.uint8)).resize((W,W),Image.BILINEAR); img.paste(im,(M,M))
    d=ImageDraw.Draw(img)
    for r_ in ROADS: d.line([P(*p) for p in r_],fill=(168,118,72),width=3)
    d.line([P(*p) for p in LOOP],fill=(168,118,72),width=2)
    d.rectangle([P(-400,-400),P(400,400)],outline=(70,70,70),width=2)
    for i in range(-400,401,100):
        d.line([P(i,-400),P(i,400)],fill=(255,255,255,0),width=1); d.line([P(-400,i),P(400,i)],fill=(255,255,255),width=1)
    return d
img=Image.new("RGB",(W+2*M+420,W+2*M+40),(246,242,232)); d=base(img)
for (px,pz),h,(tx,tz) in PERCH:
    v=np.array([tx-px,tz-pz]); v=v/np.linalg.norm(v)*h*4
    d.line([P(px,pz),P(px+v[0],pz+v[1])],fill=(60,100,220),width=2); d.ellipse([P(px+v[0]-3,pz+v[1]-3),P(px+v[0]+3,pz+v[1]+3)],outline=(60,100,220))
for i,((x,z),t) in enumerate(POIS):
    a,b=P(x,z); d.ellipse([a-6,b-6,a+6,b+6],fill=(235,110,80),outline=(90,40,30)); d.text((a+8,b-8),str(i+1),fill=(60,30,20),font=F)
for k,p in BANDS.items():
    a,b=P(*p[len(p)//2]); d.text((a-40,b+14 if b<W/2 else b-30),k,fill=(90,60,40),font=FS)
d.text(P(-20,-12),"VILLAGE",fill=(110,70,30),font=FB)
lx=W+2*M+10; y=M
d.text((lx,y),"Hearthvale map 1, 800 m: v33 exploration layout",fill="black",font=FB); y+=26
for t in ["No forest/quarry/meadow/lake zones: every resource",
 "is spread across the whole map (heatmaps sheet).",
 "Gentle landscape character only: damper SW lowland,",
 "rockier N highland, sunnier SE slopes (tint).",
 "Kept from v32: four cliff bands with slabbed faces",
 "and a ~15 deg walkable ramp up each; perches;",
 "waterfall; high bridge over the river gorge.",
 "New: 12 rocky outcrops, 4 boulder fields, 6 streams,",
 "8 ponds, outer bridle loop (r 260) for mounts."]:
    d.text((lx,y),t,fill=(40,40,40),font=F); y+=17
y+=8
for col,t in [((150,118,92),"cliff face (climbable, ore on ledges)"),((176,150,118),"crest / high ground"),((160,140,120),"rocky outcrop"),
 ((120,176,214),"lake, river, streams, ponds"),((168,118,72),"roads (<= 17 deg) + bridle loop"),((60,100,220),"glide line from perch (4:1)"),((235,110,80),"point of interest"),((238,216,174),"village (r 100)")]:
    d.rectangle([lx,y+2,lx+14,y+14],fill=col); d.text((lx+20,y),t,fill="black",font=F); y+=19
y+=8
for i,(_,t) in enumerate(POIS): d.text((lx,y),"%d %s"%(i+1,t),fill="black",font=F); y+=17
y+=6; d.text((lx,y),"Perches looking back over the village: 5 (folly), 6 (escarpment).",fill=(40,40,40),font=FS)
d.text((M,W+2*M+8),"Grid: 100 m cells. North is up. Sketch only (World, SPEC v33); nothing built until the owner and AD approve.",fill=(60,60,60),font=F)
img.save('/tmp/v33/world_800m_layout_v33.png')
# heatmaps sheet
panels=[("Choppable trees (5 kinds, T1-T4)",res["trees"],[(70,140,60),(40,110,50),(200,120,40),(140,60,120),(240,200,60)]),
 ("Rock T1: stone + copper",{k:v for k,v in res["rocks"].items() if "T1" in k},[(110,110,110),(200,110,60)]),
 ("Ore T2-T4: iron, gold, crystal, starstone",{k:v for k,v in res["rocks"].items() if "T1" not in k},[(90,90,140),(230,180,30),(120,200,230),(200,60,200)]),
 ("Forage + flower patches",res["forage"],[(220,90,140)]),("Fishing spots",res["fish"],[(30,90,200)])]
PS=0.62; PW=int(800*PS); sheet=Image.new("RGB",(3*(PW+30)+30,2*(PW+90)+40),(246,242,232)); sd=ImageDraw.Draw(sheet)
sd.text((30,8),"v33 node distribution per resource (proposed counts for Content to confirm). Shading = share of that resource in each 100 m cell; cap 15%.",fill="black",font=F)
for i,(title,dd,cols) in enumerate(panels):
    ox=30+(i%3)*(PW+30); oy=40+(i//3)*(PW+90)
    small=img.crop((M,M,M+W,M+W)).resize((PW,PW)).convert("L").convert("RGB"); small=Image.blend(small,Image.new("RGB",small.size,(255,255,255)),0.45); sheet.paste(small,(ox,oy))
    allp=[p for v in dd.values() for p in v]
    from collections import Counter
    c=Counter(p[2] for p in allp); tot=max(1,len(allp))
    ov=Image.new("RGBA",(PW,PW),(0,0,0,0)); od=ImageDraw.Draw(ov)
    for (cx,cz),k in c.items():
        f=k/tot; a=int(min(1,f/0.15)*150)
        od.rectangle([cx*100*PS,cz*100*PS,(cx+1)*100*PS-1,(cz+1)*100*PS-1],fill=(255,80,40,a))
    sheet.paste(ov,(ox,oy),ov)
    for (k,v),col in zip(dd.items(),cols):
        for x,z,_ in v:
            a,b=ox+(x+HALF)*PS,oy+(z+HALF)*PS; sd.ellipse([a-2.5,b-2.5,a+2.5,b+2.5],fill=col,outline=(30,30,30))
    sd.rectangle([ox,oy,ox+PW,oy+PW],outline=(70,70,70))
    s=max(c.values())/tot if c else 0
    sd.text((ox,oy+PW+4),"%s: %d nodes, %d of 64 cells, max cell %.0f%%"%(title,len(allp),len(c),100*s),fill="black",font=FS)
    yy=oy+PW+20
    for (k,v),col in zip(dd.items(),cols):
        sd.ellipse([ox,yy+2,ox+8,yy+10],fill=col); sd.text((ox+12,yy),"%s %d"%(k,len(v)),fill=(40,40,40),font=FS); yy+=14
# panel 6: stats text
ox=30+2*(PW+30); oy=40+(PW+90)
sd.text((ox,oy-16),"kind  nodes  100 m cells used  max cell share  median distance",fill=(80,80,80),font=FS)
for j,l in enumerate(open('/tmp/v33/stats.txt').read().split("\n")): sd.text((ox,oy+j*14),l[:70],fill="black",font=FS)
sd.text((ox,oy+len(lines)*14+10),"Rules: trees in groves/copses/lone + path & stream edges,\nnever on cliff faces or glide lanes. Rock only at cliff feet,\noutcrops, boulder fields, banks, gorge, waterfall. Better ore\non cliff ledges, gorge walls, crests, further out.",fill=(40,40,40),font=FS)
sheet.save('/tmp/v33/world_800m_v33_heatmaps.png')
