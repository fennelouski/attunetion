#!/usr/bin/env python3
"""Build a static, immutable, reviewed widget catalog. No network or provider calls."""
import argparse, hashlib, io, json, pathlib, re
from PIL import Image, ImageOps, ImageCms

def prepare(source, metadata, out, revision):
    if out.exists():
        raise ValueError("use a new output directory")
    rows=json.loads(metadata.read_text())
    if not isinstance(rows,list) or not 1<=len(rows)<=80 or revision<1:
        raise ValueError("invalid catalog size/revision")
    photos=[]; objects={}; ids=set()
    for r in rows:
        photo_id=r["id"]
        if not re.fullmatch(r"remote-photo-[a-z0-9-]{1,51}",photo_id) or photo_id in ids:
            raise ValueError("invalid/duplicate photo id")
        ids.add(photo_id)
        file=source/r["filename"]
        if file.parent != source or file.is_symlink() or not file.is_file():
            raise ValueError("unsafe input")
        def clean(t,n):
            return isinstance(t,str) and 1<=len(t)<=n and all(ord(x)>=32 and ord(x)!=127 for x in t)
        if not clean(r["name"],80) or not clean(r["category"],40):
            raise ValueError("invalid name/category")
        loc=r.get("localizedNames",{})
        if not isinstance(loc,dict) or len(loc)>24 or any(not clean(k,24) or not clean(v,80) for k,v in loc.items()):
            raise ValueError("invalid localized names")
        if file.stat().st_size>8_000_000: raise ValueError("source size")
        with Image.open(file) as im:
            if im.format not in ("JPEG","PNG") or getattr(im,"n_frames",1)!=1 or not 512<=min(im.size)<=4096 or max(im.size)>4096:
                raise ValueError("invalid image format/dimensions")
            # Preserve exact reviewed delivery JPEGs when already clean,
            # sRGB and bounded. Re-encoding otherwise strips extra metadata.
            profile=im.info.get("icc_profile")
            srgb=not profile or "srgb" in ImageCms.getProfileDescription(ImageCms.ImageCmsProfile(io.BytesIO(profile))).lower()
            safe_info={"jfif","jfif_version","jfif_unit","jfif_density","icc_profile","progressive","progression"}
            if im.format=="JPEG" and im.mode=="RGB" and srgb and set(im.info)<=safe_info and (512<=min(im.size)<=max(im.size)<=768) and file.stat().st_size<=200_000:
                data=file.read_bytes(); width,height=im.size
                im.verify()
                sha=hashlib.sha256(data).hexdigest()
                if sha in objects: raise ValueError("duplicate content")
                objects[sha]=data
                row=dict(id=photo_id,name=r["name"],category=r["category"],sha256=sha,byteLength=len(data),width=width,height=height)
                if loc: row["localizedNames"]=loc
                photos.append(row)
                continue
            image=ImageOps.exif_transpose(im).convert("RGB")
            image.thumbnail((768,768),Image.Resampling.LANCZOS)
            if min(image.size)<512: raise ValueError("image too narrow")
            for quality in (87,82,76,68,60,52):
                buf=io.BytesIO()
                image.save(buf,format="JPEG",quality=quality,optimize=True,progressive=False,exif=b"")
                data=buf.getvalue()
                if len(data)<=200_000: break
            else: raise ValueError("image too large")
            width,height=image.size
        sha=hashlib.sha256(data).hexdigest()
        if sha in objects: raise ValueError("duplicate content")
        objects[sha]=data
        row=dict(id=photo_id,name=r["name"],category=r["category"],sha256=sha,byteLength=len(data),width=width,height=height)
        if loc: row["localizedNames"]=loc
        photos.append(row)
    manifest=json.dumps(dict(schemaVersion=1,revision=revision,photos=photos),ensure_ascii=False,separators=(",",":"),sort_keys=True).encode()+b"\n"
    if len(manifest)>96_000: raise ValueError("manifest too large")
    out.mkdir(parents=True)
    for sha,data in objects.items(): (out/(sha+".jpg")).write_bytes(data)
    (out/"catalog.json").write_bytes(manifest)
    return dict(photos=len(photos),imageBytes=sum(map(len,objects.values())),manifestBytes=len(manifest),manifestSHA256=hashlib.sha256(manifest).hexdigest())
if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("source",type=pathlib.Path); p.add_argument("metadata",type=pathlib.Path);p.add_argument("out",type=pathlib.Path)
    p.add_argument("--revision",type=int,required=True)
    a=p.parse_args()
    print(json.dumps(prepare(a.source.resolve(),a.metadata,a.out,a.revision),sort_keys=True))
