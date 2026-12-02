"""生成六种敌对目标的透明图集，机首统一向右。"""
from pathlib import Path
from math import cos, sin, tau
from random import Random
from PIL import Image, ImageDraw

atlas = Image.new("RGBA", (256*3, 224*2))
for k in range(6):
    tile = Image.new("RGBA", (256, 224))
    d = ImageDraw.Draw(tile)
    rng = Random(450+k)

    def panel(points, side=1, armor=False):
        pts = [(128+x, 112+side*y) for x,y in points]
        cx = sum(x for x,y in pts)/len(pts)
        cy = sum(y for x,y in pts)/len(pts)
        d.polygon(pts, fill="#201728", outline="#9f6e86", width=3)
        inner = [(cx+(x-cx)*.88, cy+(y-cy)*.88) for x,y in pts]
        for j,(x,y) in enumerate(inner):
            x2,y2 = inner[(j+1)%len(inner)]
            colors = ["#ae899c","#775970","#4f4059","#47334b"] if armor else ["#df7884","#a64868","#812f59","#622d50"]
            d.polygon([(x,y),(x2,y2),(cx,cy)], fill=colors[(j+int(side<0))%4])

    if k<4:
        wings=[
            [(-64,10),(-39,55),(13,46),(72,18),(8,23)],
            [(-74,16),(-68,56),(-38,75),(44,64),(73,32),(49,12)],
            [(-100,78),(-63,28),(62,9),(30,21),(-43,49)],
            [(-99,18),(-84,77),(-28,95),(48,89),(100,56),(58,47),(-3,59),(22,18)]
        ]
        for s in (-1,1):
            panel(wings[k],s,k in (1,3))
            if k in (1,3):
                for j in range(3):
                    x=-52+j*31
                    panel([(x,31),(x+21,27),(x+17,45),(x-8,52)],s)
            for j in range(3):
                x=-38+j*14
                d.line([(128+x,112+s*28),(135+x,112+s*23)],fill="#ffc4b1",width=3)
        nose=[86,65,109,95][k]; waist=[21,34,13,40][k]
        panel([(-77,0),(-43,-waist),(17,-waist),(nose,0),(23,waist),(-43,waist)],armor=True)
        for s in (-1,1):
            d.line([(83,112+s*9),(114,112+s*14),(160,112+s*4)],fill="#e04f79",width=4)
        d.polygon([(108,112),(130,103),(154,112),(130,120)],fill="#ff7194")
        d.line([(121,112),(143,111)],fill="#ffefd4",width=4)
    else:
        rings=[]
        for radius in [82,54,24]:
            rings.append([(128+cos(i*tau/11)*radius*rng.uniform(.84,1.12),
                           112+sin(i*tau/11)*radius*rng.uniform(.82,1.1)) for i in range(11)])
        colors=["#796b78","#534953","#ada0a0","#38323e","#9c847b"] if k==4 else ["#773841","#ac4f43","#603546","#ca6850","#432b37"]
        for i in range(11):
            j=(i+1)%11
            for a,b in zip(rings,rings[1:]):
                for tri in [[a[i],a[j],b[i]],[b[i],a[j],b[j]]]:d.polygon(tri,fill=rng.choice(colors))
            d.polygon([rings[-1][i],rings[-1][j],(126,107)],fill=rng.choice(colors))
            if k==5 and i%2==0:d.line([rings[0][i],rings[1][i],rings[2][i]],fill="#ffa174",width=3)
    atlas.paste(tile,(k%3*256,k//3*224))
atlas.save(Path(__file__).resolve().parents[1]/"assets/voyage/hostiles.png")
