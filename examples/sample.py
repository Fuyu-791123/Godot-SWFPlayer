"""Build an original, script-free SWF 9 test movie. No source art required."""
import math,struct,zlib
from pathlib import Path
pack=lambda fmt,*vals:struct.pack('<'+fmt,*vals)
def tag(code,data=b''):
 n=len(data)
 return pack('H',code*64+min(n,63))+(pack('I',n) if n>=63 else b'')+data
def bits(v,n):return format(v%2**n,f'0{n}b')
def stream(s):
 s+='0'*(-len(s)%8)
 return int(s,2).to_bytes(len(s)//8,'big')
def rect(*values):return stream(bits(16,5)+''.join(bits(x,16) for x in values))
def point(i,r):
 angle=math.pi*i/8-math.pi/2
 return round(r*math.cos(angle)),round(r*math.sin(angle))
def path(start):
 def pair(x,y):return bits(x,14)+bits(y,14)
 def pos(i):return point(i,(2800 if i%2==0 else 1270) if start else 2310)
 x,y=pos(0)
 s=('00010000' if start else '00000000')+('000101' if start else '000001')+bits(14,5)+pair(x,y)+('1' if start else '')
 for i in range(1,17):
  u,v=pos(i)
  if start:s+='11'+bits(12,4)+'1'+pair(u-x,v-y)
  else:
   a,b=point(i-0.5,2310/math.cos(math.pi/16))
   s+='10'+bits(12,4)+pair(a-x,b-y)+pair(u-a,v-b)
  x,y=u,v
 return stream(s+'000000')
def generate():
 n=96
 shape=bytes([1,0,64,231,193,255,175,155,255,255,0])+path(True)
 morph=pack('H',1)+rect(-2800,2800,-2800,2800)+rect(-2311,2311,-2311,2311)+pack('I',len(shape))+shape+path(False)
 body=rect(0,12000,0,7600)+pack('HH',24*256,n)+tag(69,bytes(4))+tag(46,morph)
 matrix=stream('00'+bits(14,5)+bits(6000,14)+bits(3800,14))
 for i in range(n):
  if i in (0,48):body+=tag(43,(b'bloom' if i==0 else b'return')+bytes(1))
  ratio=round(65535*(1-math.cos(math.tau*i/n))/2)
  place=pack('BHH',22,1,1)+matrix if i==0 else pack('BH',17,1)
  body+=tag(26,place+pack('H',ratio))+tag(1)
 body+=tag(0)
 return b'CWS'+bytes([9])+pack('I',8+len(body))+zlib.compress(body)
def matrix(x,y,scale=1,angle=0):
 a=round(scale*math.cos(angle)*65536)
 b=round(scale*math.sin(angle)*65536)
 return stream('1'+bits(18,5)+bits(a,18)*2+'1'+bits(18,5)+bits(b,18)+bits(-b,18)+bits(16,5)+bits(round(x*20),16)+bits(round(y*20),16))

def place(depth,symbol,x,y,scale=1,angle=0):
 head=pack('BHH',6,depth,symbol) if symbol else pack('BH',5,depth)
 return tag(26,head+matrix(x,y,scale,angle))

def satellite():
 n=120
 body=rect(0,12000,0,7600)+pack('HH',30*256,n)+tag(69,bytes(4))
 for i,rgb in enumerate([(71,226,193),(173,151,255),(255,193,111)],1):
  body+=tag(32,pack('H',i)+rect(-2800,2800,-2800,2800)+bytes([1,0,*rgb,255,0])+path(True))
 clip=pack('HH',4,60)
 for i in range(60):
  a=math.tau*i/60
  clip+=place(1,2 if not i else 0,0,0,.30,-a)
  clip+=place(2,3 if not i else 0,53*math.cos(a),53*math.sin(a),.065,a)+tag(1)
 body+=tag(39,clip+tag(0))
 for i in range(n):
  a=math.tau*i/n
  if i in (0,60):body+=tag(43,(b'orbit' if i==0 else b'eclipse')+bytes(1))
  body+=place(1,1 if i==0 else 0,300,190,.58+.1*math.sin(a*2),a/2)
  body+=place(2,4 if i==0 else 0,300+182*math.cos(a),190+103*math.sin(a))
  if i<60:body+=place(3,3 if i==0 else 0,300-182*math.cos(a),190-103*math.sin(a),.18,-a)
  elif i==60:body+=tag(28,pack('H',3))
  body+=tag(1)
 body+=tag(0)
 return b'FWS'+bytes([9])+pack('I',8+len(body))+body

if __name__=='__main__':
 Path(__file__).with_name('orbit.swf').write_bytes(generate())
 Path(__file__).with_name('satellite.swf').write_bytes(satellite())
