"""Evaluate only the pinned Pleias math specialist on original benchmark crops; no auto routing."""
import sys,types,pathlib,json,cv2,numpy as np,time,resource,argparse
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument("--pleias",type=pathlib.Path,required=True)
parser.add_argument("--fixtures",type=pathlib.Path,required=True)
parser.add_argument("--output",type=pathlib.Path,required=True)
args=parser.parse_args()
pkg=types.ModuleType('pleias_ocr');pkg.__path__=[str((args.pleias/'pleias_ocr').resolve())];sys.modules['pleias_ocr']=pkg
from pleias_ocr.runtime import OrtSession
from pleias_ocr.math1d import Math1DReader,line_crop
base=args.pleias/'onnx'
m=json.loads((base/'manifest.json').read_text());models=m['models'];c=m['configs']
cfg={k:json.loads((base/c[k]).read_text()) for k in ('math_config','pregate','accept')}
start=time.monotonic()
reader=Math1DReader(OrtSession(base/models['math_enc'],threads=1,device='cpu'),OrtSession(base/models['math_dec'],threads=1,device='cpu'),base/c['math_vocab'],cfg['math_config'],cfg['pregate'],cfg['accept'],m['defaults'])
print('init_seconds',time.monotonic()-start,flush=True)
rows=[]
for row in json.loads(args.fixtures.read_text()):
 name=row['id'].split('_')[0]
 if name not in ('square','decimal','negative','fraction','stacked','linear','empty','bangla'):continue
 # Fixture manifest paths are relative to generator working directory or absolute.
 image_path=pathlib.Path(row['image'])
 if not image_path.is_absolute(): image_path=args.fixtures.parent/image_path
 im=cv2.imread(str(image_path),0); ys,xs=np.nonzero(im<180)
 if not len(xs):
  # No OCR request from production on white crop, just diagnostic here.
  print(row['id'],'preflight empty, not inferred',flush=True);continue
 crop=line_crop(im,(xs.min(),ys.min(),xs.max()+1,ys.max()+1), reader.mcfg)
 start=time.monotonic(); res, score=reader.read_crops([crop],bs=1)[0]
 row={'id':row['id'],'text':res,'score':score,'seconds':round(time.monotonic()-start,3)}
 print(row,flush=True);rows.append(row)
print('peak_rss_kib',resource.getrusage(resource.RUSAGE_SELF).ru_maxrss,flush=True)
files=[models['math_enc'],models['math_dec'],c['math_vocab'],c['math_config'],c['pregate'],c['accept']]
print('bundle_bytes',sum((base/p).stat().st_size for p in files),flush=True)
args.output.write_text(json.dumps(rows,ensure_ascii=False,indent=2)+'\n')
