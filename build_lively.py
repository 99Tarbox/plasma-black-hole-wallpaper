#!/usr/bin/env python3
"""Packs web/ for Lively Wallpaper (Windows): settings are read from web/main.js so both lists always match."""
import json,os,re,subprocess,sys,zipfile
here=os.path.dirname(os.path.abspath(__file__)); os.chdir(here); ver=sys.argv[1]; out=sys.argv[2]
subprocess.check_call([sys.executable,'build_web.py'])
js=open('web/main.js').read(); block=re.search(r'const CONTROLS = (\[.*?\n\])',js,re.S)[1]
controls=json.loads(subprocess.check_output(['node','-e','console.log(JSON.stringify('+block+'))']))
props={}
for name,label,default,*rest in controls:
    if isinstance(default,bool): props[name]={'type':'checkbox','text':label,'value':default}
    elif isinstance(rest[0],list): props[name]={'type':'dropdown','text':label,'value':default,'items':rest[0]}
    else: lo,hi,step,unit=rest; props[name]={'type':'slider','text':label+(f' ({unit.strip()})' if unit and '(' not in label else ''),'value':default,'min':lo,'max':hi,'step':step}
info={'AppVersion':'2.0.6.1','Title':'Black Hole','Thumbnail':'thumbnail.jpg','Preview':'preview.gif',
 'Desc':'A rotating black hole with a glowing disk, computed live from the physics of bent light. Tick "Visiting star" in its settings to see one torn apart. Version '+ver+'.',
 'Author':'99Tarbox','License':'GPL-2.0-or-later, see LICENSE','Contact':'https://github.com/99Tarbox/plasma-black-hole-wallpaper',
 'Type':1,'FileName':'index.html','Arguments':'--pause-event true','IsAbsolutePath':False}
if os.path.exists(out): os.remove(out)
with zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED) as z:
    for f in ('index.html','main.js','shaders.js'): z.write('web/'+f,f)
    for f in ('thumbnail.jpg','preview.gif'): z.write('lively/'+f,f)
    z.write('github/LICENSE' if os.path.exists('github/LICENSE') else 'LICENSE','LICENSE')
    z.writestr('LivelyInfo.json',json.dumps(info,indent=2)); z.writestr('LivelyProperties.json',json.dumps(props,indent=2))
print(out,os.path.getsize(out)//1024,'KB')
