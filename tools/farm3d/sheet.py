import sys,glob,re
from PIL import Image
pat,out,w=sys.argv[1],sys.argv[2],int(sys.argv[3]); H=int(sys.argv[4]) if len(sys.argv)>4 else 330
fs=[f for f in sorted(glob.glob('out/*.png')) if re.search(pat,f)]
im=[Image.open(f).convert('RGBA') for f in fs]; im=[i.resize((max(1,int(i.width*min(H/i.height,H/i.width))),max(1,int(i.height*min(H/i.height,H/i.width)))),Image.LANCZOS) for i in im]
rows=(len(im)+w-1)//w; S=Image.new('RGBA',(w*(H+6),rows*(H+6)),(124,196,74,255))
for k,i in enumerate(im): S.alpha_composite(i,((k%w)*(H+6)+(H-i.width)//2,(k//w)*(H+6)+H-i.height))
S.convert('RGB').save(out)
