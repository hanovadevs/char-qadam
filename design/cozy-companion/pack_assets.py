"""Validate and pack Blender renders; only atlases/static PNGs ship in Flutter."""
import hashlib
import json
from pathlib import Path
from PIL import Image, ImageDraw

ROOT=Path(__file__).resolve().parents[2]
SOURCE=Path(__file__).resolve().parent
CLIPS=['rest','walk','wave','point','cheer','ready','wait','reassure','idle','wiggle','love','gift','peek']
FRAME=192
FRAMES=60
ASSETS=ROOT/'mobile/assets/companion'


def pack():
    # Validate the entire set before replacing any live asset.
    frames={}
    for clip in CLIPS:
        paths=sorted((SOURCE/'renders'/clip).glob('*.png'))
        assert len(paths)==(1 if clip=='rest' else FRAMES),(clip,'missing frames',len(paths))
        frames[clip]=[]
        for path in paths:
            with Image.open(path) as image:
                frame=image.convert('RGBA')
            assert frame.size in ((FRAME,FRAME),(384,384)),(clip,'wrong dimensions')
            bounds=frame.getchannel('A').getbbox()
            assert bounds and min(bounds[:2])>2 and max(bounds[2:])<frame.width-2,(clip,path,'clipped',bounds)
            frames[clip].append(frame)
    master_size=frames['walk'][0].width
    assert all(frame.width == master_size for clip in frames.values() for frame in clip)
    master_anchor=[master_size//2,round(350*master_size/384)]
    manifest=dict(version=4,authoring='Blender 5.2.1 continuous skinned cloth',
                  character='Cozy walking companion',runtimeFrameSize=[FRAME,FRAME],
                  masterFrameSize=[master_size,master_size],columns=6,rows=10,cropOffset=[0,0],
                  footAnchor=master_anchor,clips={})
    sheet=Image.new('RGB',(1000,5*290),'#FFF4E4')
    draw=ImageDraw.Draw(sheet)
    total=0
    for i,clip in enumerate(CLIPS):
        atlas=Image.new('RGBA',(6*FRAME,10*FRAME))
        for n,frame in enumerate(frames[clip]):
            thumb=frame.resize((FRAME,FRAME),Image.Resampling.LANCZOS)
            atlas.paste(thumb,((n%6)*FRAME,(n//6)*FRAME))
        path=ASSETS/('static/rest.png' if clip=='rest' else f'animations/{clip}.png')
        path.parent.mkdir(parents=True,exist_ok=True)
        (thumb if clip=='rest' else atlas).save(path,optimize=True)
        total+=path.stat().st_size
        pose=frames[clip][len(frames[clip])//2]
        preview=pose.resize((270,270),Image.Resampling.LANCZOS)
        sheet.paste(preview,((i%3)*333+30,(i//3)*290),preview)
        draw.text(((i%3)*333+135,(i//3)*290+270),clip,fill='#3F352C')
        manifest['clips'][clip]=dict(frames=len(frames[clip]),fps=40 if clip=='walk' else 24,loop=clip=='walk',
            columns=6,atlas=None if clip=='rest' else f'assets/companion/animations/{clip}.png',
            canvas=[master_size,master_size],bounds=list(pose.getchannel('A').getbbox()),anchor=master_anchor,
            fallback='assets/companion/static/rest.png',
            decodedBytes=FRAME*FRAME*4*(1 if clip=='rest' else FRAMES),
            sha256=hashlib.sha256(path.read_bytes()).hexdigest())
    (ASSETS/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n',encoding='utf-8')
    sheet.save(SOURCE/'contact-sheet.png')
    walk = [Image.alpha_composite(Image.new('RGBA', (FRAME, FRAME), '#FEF8EC'),
            f.resize((FRAME, FRAME), Image.Resampling.LANCZOS)).convert('RGB')
            for f in frames['walk']]
    walk[0].save(SOURCE/'walk-preview.gif', save_all=True, append_images=walk[1:],
                 duration=[20,30]*30, loop=0)
    wave = [Image.alpha_composite(Image.new('RGBA', (FRAME, FRAME), '#FEF8EC'),
            f.resize((FRAME, FRAME), Image.Resampling.LANCZOS)).convert('RGB')
            for f in frames['wave']]
    wave[0].save(SOURCE/'reaction-preview.gif', save_all=True, append_images=wave[1:],
                 duration=[40,40,40,40,40,50]*10, loop=0)
    walk_sheet = Image.new('RGB', (FRAME*6, FRAME), '#FEF8EC')
    for n,index in enumerate(range(0,60,10)):
        walk_sheet.paste(walk[index], (n*FRAME, 0))
    walk_sheet.save(SOURCE/'walk-contact-sheet.png')
    print(f'Runtime PNG bytes: {total}; max decoded atlas: {FRAME*FRAME*FRAMES*4}')


if __name__=='__main__': pack()
