"""Generate the 28 script-free timeline probes in a temporary directory."""
from pathlib import Path
import sys
import tempfile
import subprocess

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "examples"))
from sample import bits, pack, stream, matrix, rect, tag, place
from math import tau

def splice(frames):
    return b''.join(frame+tag(1) for frame in frames)
def clip(i,frames):
    return tag(39,pack('HH',i,len(frames))+splice(frames)+tag(0))
def remove(depth):
    return tag(28,pack('H',depth))
def store(name,definitions,frames):
    body=rect(0,12000,0,7600)+pack('HH',24*256,len(frames))+tag(69,bytes(4))+definitions+splice(frames)+tag(0)
    swf=b'FWS\x09'+pack('I',8+len(body))+body
    (OUT / (name + ".swf")).write_bytes(swf)

def polygon(symbol,coords,rgb):
    values=[(round(x*20),round(y*20)) for x,y in coords]
    n=15
    x,y=values[0]
    s="00010000"+"000101"+bits(n,5)+bits(x,n)+bits(y,n)+"1"
    for a,b in values[1:]+values[:1]:
        s+="11"+bits(n-2,4)+"1"+bits(a-x,n)+bits(b-y,n)
        x,y=a,b
    limits=(min(x for x,y in values),max(x for x,y in values),min(y for x,y in values),max(y for x,y in values))
    return tag(32,pack('H',symbol)+rect(*limits)+bytes([1,0,*rgb,255,0])+stream(s+"000000"))
def block(i,rgb,w=18,h=12):
    return polygon(i,[(-w,-h),(w,-h),(w,h),(-w,h)],rgb)
def cx(color):
    n=10
    return stream('01'+bits(n,4)+''.join(bits(c,n) for c in color))
def put(depth,id,x=None,y=None,scale=1.,angle=0.,ratio=None,color=None,move=False):
    flags=int(move)|(2 if id is not None else 0)|(4 if x is not None else 0)|(8 if color is not None else 0)|(16 if ratio is not None else 0)
    data=pack('BH',flags,depth)
    if id is not None:data+=pack('H',id)
    if x is not None:
        assert y is not None
        data+=matrix(x,y,scale,angle)
    if color is not None:data+=cx(color)
    if ratio is not None:data+=pack('H',ratio)
    return tag(26,data)
def diagnostic():
    shapes=b''.join(block(i,c,16,10) for i,c in enumerate([(255,0,0),(0,255,0),(0,0,255),(255,255,0)],1))
    colors=clip(6,[place(1,1,0,0)]+[remove(1)+place(1,i,0,0) for i in [2,3]])
    alt=clip(8,[place(1,3,0,0)]+[remove(1)+place(1,i,0,0) for i in [1,2]])
    wrapper=clip(5,[place(1,6,0,0)])
    alt_wrapper=clip(9,[place(1,8,0,0)])
    defs=shapes+colors+alt+wrapper+alt_wrapper
    marker=place(3,4,300,270)
    default=put(1,5,95,100,ratio=0)
    def mk(name,rows,extra=b""):
        store(name,defs+extra,rows)
    mk('same_depth_reinsert_mid',[default+marker,b'',remove(1)+default,b'',b''])
    mk('same_depth_tag_replace_mid',[default+marker,b'',put(1,5,move=True),b'',b''])
    # Momentary removal at the destination frame (only at loop restart in steady playback).
    # Separate same-frame remove/create in an otherwise empty first row is an ordinary no-op on first display.
    mk('same_depth_reinsert_first',[remove(1)+default+marker,b'',b'',b''])
    mk('replace_id_at_seam',[default+marker,b'',put(1,9,move=True),b''])
    mk('matrix_color_move',[default+marker,put(1,None,175,100,color=(128,256,256,256),move=True),
       put(1,None,95,100,color=(256,128,256,256),move=True),put(1,None,color=(256,256,128,256),move=True)])
    ratios=[(0,0),(271,271),(0,65535),(31000,31001),(0,None),(None,12000)]
    for i,(a,b) in enumerate(ratios):
        start=put(1,5,95,100,ratio=a)
        end=put(1,None,ratio=b,move=True) if b is not None else b''
        middle=put(1,None,ratio=1234,move=True) if i==4 else b''
        if i==4:end=put(1,None,ratio=0,move=True)
        mk('ratio_edges_%d'%i,[start+marker,middle,end,b''])
    for name,a,b in [("same_mid_ratio_matched",33,33),("same_mid_ratio_differs",33,34)]:
        mk(name,[put(1,5,95,100,ratio=a)+marker,b'',
                 put(1,5,ratio=b,move=True),b'',b''])
    for ratio_new in (None,0,100,32768):
        suffix="absent" if ratio_new is None else str(ratio_new)
        mk("different_mid_ratio_"+suffix,
           [put(1,5,95,100,ratio=100)+marker,b'',put(1,9,ratio=ratio_new,move=True),b'',b''])
    for i,(a,b) in enumerate([(100,None),(100,0),(100,100),(100,101),(None,100),(None,0)]):
        start=put(1,5,95,100,ratio=a)
        end=put(1,None,ratio=b,move=True) if b is not None else b''
        mk("matrix_guard_ratio_%d"%i,[start+marker,b'',end,b''])
    mk("same_depth_replace_named_style",[default+marker,b'',put(1,5,120,100,color=(128,256,128,256),move=True),b'',b''])
    pulse=clip(10,[place(1,5,0,0),place(1,0,80,0),b''])
    mk('ancestor_removed_reinserted',[place(1,10,95,100)+marker,b'',remove(1),b'',place(1,10,95,100),b''],pulse)
    mk('ancestor_enters_late',[marker,place(1,10,95,100),b'',b'',b''],pulse)
    mk('ancestor_seam',[place(1,10,95,100)+marker,b''],pulse)


def windmill():
    # Original small illustrated loop: timber body, roof, rotor with rotating
    # sails, lamp and a three-phase puff in a 2-frame outer wrapper.
    body=polygon(21,[(-46,32),(46,32),(39,-33),(-39,-33)],(194,146,94))
    roof=polygon(22,[(-50,-25),(0,-67),(50,-25)],(148,57,48))
    door=polygon(23,[(-12,30),(12,30),(12,4),(-12,4)],(79,50,51))
    sail=polygon(24,[(2,-8),(76,-12),(79,8),(2,8)],(232,220,186))
    spar=block(25,(66,91,103),45,3)
    hub=block(26,(96,58,58),9,9)
    lamp=block(27,(240,198,68),12,8)
    puff=polygon(28,[(-10,3),(0,-8),(14,-8),(22,1),(14,8),(0,8)],(192,211,220))
    base=clip(29,[place(1,21,0,0)+place(2,22,0,0)+place(3,23,0,0)])
    arm=clip(30,[place(1,25,30,0)+place(2,24,0,0)])
    rotor_defs=place(1,30,0,0)+place(2,30,0,0,1,tau/3)+place(3,30,0,0,1,tau*2/3)+place(4,26,0,0)
    rotor_model=clip(31,[rotor_defs])
    rotor=clip(32,[place(1,31 if i==0 else 0,0,0,1,i*tau/27) for i in range(9)])
    smoke=clip(33,[
        put(1,28 if i==0 else None,5+i*8,-8-i*8,scale=1+i/7.,
            color=(256,256,256,256-40*i),move=i>0) for i in range(5)
    ])
    assembly=clip(34,[
        place(1,29,0,0)+place(2,27,0,-10)+place(3,32,0,-42)+place(4,33,52,-51),
        put(2,None,color=(196,232,256,256),move=True)])
    defs=body+roof+door+sail+spar+hub+lamp+puff+base+arm+rotor_model+rotor+smoke+assembly
    # Main windmill visible through the 4-frame loop; the small second mill goes away and comes back.
    root=[place(1,34,190,210)+place(3,4,300,270),place(2,34,445,215,.64),remove(2),place(2,34,445,215,.64)]
    store("windmill",block(4,(255,255,0),6,6)+defs,root)

if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as folder:
        OUT = Path(folder)
        diagnostic()
        windmill()
        engine = sys.argv[1] if len(sys.argv) > 1 else "godot"
        subprocess.run([engine, "--headless", "-s", "tests/boundaries.gd", "--", folder],
                       cwd=Path(__file__).resolve().parents[1], check=True)
