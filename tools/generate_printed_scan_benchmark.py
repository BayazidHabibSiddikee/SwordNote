"""Generate original raster-only printed exam crops for offline OCR evaluation."""
from PIL import Image,ImageDraw,ImageFont,ImageFilter
from pathlib import Path
from reportlab.pdfgen import canvas
from reportlab.lib.utils import ImageReader
import argparse, json, fitz
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument("--output",type=Path,required=True)
args=parser.parse_args()
args.output=args.output.resolve()
args.output.mkdir(parents=True,exist_ok=True)
root=args.output/'fixtures';root.mkdir(exist_ok=True)
latin='/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf'
bengali='/usr/share/fonts/truetype/noto/NotoSerifBengali-Regular.ttf'
cases=[
 ('linear','Solve 2x + 3 = x + 7.','en','x=4'),
 ('weight','F = mg; m = 2 kg, g = 9.8 m/s².','en','F=19.6 N'),
 ('ohm','V = IR; I = 2 A, R = 3 Ω.','en','V=6 V'),
 ('square','x² = 4','en','x=-2,2'),
 ('decimal','0.25x = 0.5x − 1','en','x=4'),
 ('negative','3x − 8 = −2','en','x=2'),
 ('kinetic','E = ½mv²; m = 4 kg, v = 3 m/s.','en','E=18 J'),
 ('bangla','২ কেজি ভরের বস্তুর ত্বরণ ৩ মিটার প্রতি সেকেন্ড বর্গ। বল কত?','bn','F=6 N'),
 ('bangla_linear','সমীকরণটি সমাধান করো: 2x + 3 = 11','bn','x=4'),
 ('fraction','x/2 = (x + 1)/3','en','x=2'),
 ('stacked','(x + 1)/3 = 5','stacked','x=14'),
 ('empty','','en','none'),
]
manifest=[]
for name,expected,lang,answer in cases:
 for variant in ['clean','degraded']:
  page=Image.new('RGB',(2480,3508),'white');d=ImageDraw.Draw(page)
  # Nearby question is deliberately printed outside the target crop.
  f=ImageFont.truetype(latin,52)
  d.text((180,170),'SwordNote practice — original benchmark',font=f,fill='black')
  d.text((180,850),'Next question: solve x + 9 = 17.',font=f,fill='black')
  box=(160,420,2300,740)
  if lang=='stacked':
   d.text((220,462),'x + 1',font=f,fill='black');d.line((210,535,395,535),fill='black',width=3)
   d.text((289,542),'3',font=f,fill='black');d.text((430,510),'= 5',font=f,fill='black')
  elif name=='bangla_linear':
   prefix,formula=expected.split(': ',1); prefix+=': '
   bf=ImageFont.truetype(bengali,52)
   d.text((205,500),prefix,font=bf,fill='black')
   d.text((205+bf.getlength(prefix),500),formula,font=f,fill='black')
  else:
   d.text((205,500),expected,font=ImageFont.truetype(bengali if lang=='bn' else latin,52),fill='black')
  if variant=='degraded':
   # Light optical-like blur and lower resolution, but fixed target crop.
   page=page.resize((1240,1754),Image.Resampling.LANCZOS).resize(page.size,Image.Resampling.BICUBIC).filter(ImageFilter.GaussianBlur(0.9))
  stem=f'{name}_{variant}'; pdf=root/f'{stem}.pdf'
  c=canvas.Canvas(str(pdf),pagesize=(595.2,841.92));c.drawImage(ImageReader(page),0,0,595.2,841.92);c.showPage();c.save()
  doc=fitz.open(pdf); pg=doc[0]; assert not pg.get_text().strip(),stem
  pg.get_pixmap(matrix=fitz.Matrix(300/72,300/72),clip=fitz.Rect(*(a*72/300 for a in box))).save(str(root/f'{stem}.png')); doc.close()
  img=root/f'{stem}.png'; assert img.exists()
  manifest.append(dict(id=stem,expected=expected,lang=lang,answer=answer,image=str(img),pdf=str(pdf),variant=variant))
(args.output/'fixtures.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2))
