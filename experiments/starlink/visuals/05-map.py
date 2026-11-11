import sys
mode = sys.argv[1]  # start | end
N = {
 "u1":("Rate and delay",200,30),"u6":("How Starlink is built",500,30),
 "u2":("Bottleneck queues",200,100),
 "u3":("Tail vs head drop",80,170),"u4":("Queue management",250,170),"u5":("Congestion control",420,170),"u7":("Where Starlink queues",600,170),
 "u8":("How they measured",250,240),
 "u9":("Finding: head-drop",90,310),"u10":("Finding: bandwidth",400,310),"u11":("Finding: Starlink AQM",610,310),
 "u12":("Reconfig and flows",500,380),"u13":("BBR beats CUBIC",350,450)}
E = {"u2":["u1"],"u3":["u2"],"u4":["u2"],"u5":["u1","u2"],"u7":["u2","u6"],"u8":["u3","u5"],
 "u9":["u3","u7","u8"],"u10":["u7","u8"],"u11":["u4","u7","u8"],"u12":["u10","u11"],"u13":["u5","u10","u11","u12"]}
if mode=="start":
  S={"u1":"have","u2":"have","u3":"have","u5":"have","u6":"have","u7":"today","u9":"part","u13":"part","u4":"open","u8":"open"}
else:
  S={"u1":"have","u2":"have","u3":"have","u5":"have","u6":"have","u7":"new","u9":"part","u13":"part","u4":"open","u8":"next"}
style={"have":("var(--success)","var(--success)",""),"today":("var(--warning)","var(--warning)",""),"new":("var(--warning)","var(--warning)",""),
 "open":("none","var(--info)",""),"next":("none","var(--warning)",""),"part":("none","var(--success)","5 4"),"later":("none","var(--border)","")}
out=[]
for k,ns in E.items():
  x2,y2=N[k][1],N[k][2]
  for n in ns:
    x1,y1=N[n][1],N[n][2]
    out.append(f'<line x1="{x1}" y1="{y1+18}" x2="{x2}" y2="{y2-18}" stroke="var(--muted-foreground)" stroke-opacity="0.45" stroke-width="1.5"/>')
for k,(t,x,y) in N.items():
  st=S.get(k,"later"); fill,stroke,dash=style[st]
  filled = fill!="none"
  tc = "var(--background)" if filled else "var(--foreground)"
  op = "0.55" if st=="later" else "1"
  out.append(f'<g opacity="{op}"><rect x="{x-78}" y="{y-18}" width="156" height="36" rx="8" fill="{fill if filled else "var(--background)"}" stroke="{stroke}" stroke-width="2" stroke-dasharray="{dash}"/><text x="{x}" y="{y+5}" text-anchor="middle" font-size="13" font-weight="{600 if st in ("today","new","next") else 400}" fill="{tc}">{t}</text></g>')
svg='<svg viewBox="0 0 700 480" width="100%" style="max-width:700px;display:block">'+"".join(out)+'</svg>'
leg=[("var(--success)","solid","have"),("var(--warning)","solid","today" if mode=="start" else "new today"),("var(--info)","outline","open now")]
if mode=="end": leg.append(("var(--warning)","outline","next"))
leg.append(("var(--success)","dash","partly seen"))
def chip(c,k,l):
  b = f"background:{c};" if k=="solid" else ""
  bd = "dashed" if k=="dash" else "solid"
  return f'<span style="display:inline-flex;align-items:center;gap:6px;margin-right:16px"><span style="width:14px;height:14px;border-radius:4px;border:2px {bd} {c};{b}"></span>{l}</span>'
legend='<div style="font-size:13px;margin:8px 0 14px">'+"".join(chip(*x) for x in leg)+'</div>'
if mode=="start":
  card='''<div style="background:var(--card);border-radius:var(--radius);padding:16px;font-size:15px;line-height:1.5">
<div><b>Today: Where Starlink queues</b></div>
<div style="color:var(--muted-foreground)">Why first: every finding in the paper is about <b>these two queues</b>.</div>
<div style="margin-top:10px"><b>Goal:</b> know where the queues sit and how the satellite <b>splits the grants</b>.</div>
<ol style="margin:8px 0 0 20px;padding:0">
<li><s>Where the queues sit</s> (done just now)</li>
<li><s>How the satellite learns demand</s> (done just now)</li>
<li><b>How the grants are split</b></li>
<li>A closing puzzle</li></ol></div>'''
else:
  card=open(sys.argv[2]).read()
print(f'<!doctype html><html><body><div style="font-family:var(--font-sans)">{svg}{legend}{card}</div></body></html>')
