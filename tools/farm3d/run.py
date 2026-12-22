import sys,time,re
from models import *
import models
try:
    from models2 import *
except ImportError: pass
pat,part,of=sys.argv[1],int(sys.argv[2]),int(sys.argv[3])
os.makedirs('out',exist_ok=True)
names=[n for n in ITEMS if re.search(pat,n)][part::of]
for n in names:
    if os.path.exists(f"out/{n}.json"): continue
    t=time.time(); f,s,u,k=ITEMS[n]; render(n,f,s,u,**k); print(n,round(time.time()-t,1),flush=True)
