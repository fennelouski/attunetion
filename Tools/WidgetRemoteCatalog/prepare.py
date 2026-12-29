#!/usr/bin/env python3
"""Build a static, immutable, reviewed widget catalog. No network or provider calls."""
import argparse, hashlib, io, json, pathlib, re
from PIL import Image, ImageOps, ImageCms

def prepare(source, metadata, out, revision, schema=1, prior_manifest=None, prior_sha=None, localized_categories=None):
    if out.exists():
        raise ValueError("use a new output directory")
    rows=json.loads(metadata.read_text())
    if not isinstance(rows,list) or (schema==1 and not rows) or revision<1 or schema not in (1,2):
        raise ValueError("invalid catalog size/revision")
    photos=[]; objects={}; ids=set(); prior_hashes=set(); prior_count=0; prior_categories={}
    def clean(t,n):
        return isinstance(t,str) and 1<=len(t)<=n and all(ord(x)>=32 and ord(x)!=127 for x in t)
    if schema==2:
        if prior_manifest is None or not isinstance(prior_sha,str) or not re.fullmatch(r"[0-9a-f]{64}",prior_sha):
            raise ValueError("v2 requires an exact prior manifest pin")
        prior_bytes=prior_manifest.read_bytes()
        if len(prior_bytes)>512*1024 or hashlib.sha256(prior_bytes).hexdigest()!=prior_sha:
            raise ValueError("prior manifest pin mismatch")
        previous=json.loads(prior_bytes)
        previous_schema=previous.get("schemaVersion")
        if previous_schema not in (1,2) or not 1<=len(previous.get("photos",[]))<=(80 if previous_schema==1 else 720) or previous.get("revision",0)<1 or (previous_schema==1 and len(prior_bytes)>96_000):
            raise ValueError("prior manifest invalid")
        if previous_schema==2 and revision<=previous["revision"]:raise ValueError("v2 revision must increase")
        photos=list(previous["photos"]); prior_count=len(photos);prior_categories=previous.get("localizedCategories",{})
        if not isinstance(prior_categories,dict):raise ValueError("prior localized category invalid")
        for p in photos:
            if not re.fullmatch(r"remote-photo-[a-z0-9-]{1,51}",p["id"]) or not re.fullmatch(r"[0-9a-f]{64}",p["sha256"]) or p["id"] in ids or p["sha256"] in prior_hashes:
                raise ValueError("prior duplicate or invalid identity")
            ids.add(p["id"]);prior_hashes.add(p["sha256"])
    elif prior_manifest is not None or prior_sha is not None or localized_categories is not None:
        raise ValueError("v1 does not accept a replacement prior/catalog categories")
    if len(photos)+len(rows)>(80 if schema==1 else 720):raise ValueError("catalog too large")
    for r in rows:
        photo_id=r["id"]
        if not re.fullmatch(r"remote-photo-[a-z0-9-]{1,51}",photo_id) or photo_id in ids:
            raise ValueError("invalid/duplicate photo id")
        ids.add(photo_id)
        file=source/r["filename"]
        if file.parent != source or file.is_symlink() or not file.is_file():
            raise ValueError("unsafe input")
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
                if sha in objects or sha in prior_hashes: raise ValueError("duplicate content")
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
        if sha in objects or sha in prior_hashes: raise ValueError("duplicate content")
        objects[sha]=data
        row=dict(id=photo_id,name=r["name"],category=r["category"],sha256=sha,byteLength=len(data),width=width,height=height)
        if loc: row["localizedNames"]=loc
        photos.append(row)
    catalog=dict(schemaVersion=schema,revision=revision,photos=photos)
    if localized_categories is not None:
        values=json.loads(localized_categories.read_text());allowed={x["category"] for x in photos}
        if not isinstance(values,dict) or not set(values)<=allowed:raise ValueError("unknown localized category")
        for category,names in values.items():
            if not isinstance(names,dict) or len(names)>24 or any(not clean(k,24) or not clean(v,80) for k,v in names.items()):raise ValueError("invalid localized category")
        prior_categories={**prior_categories,**values}
    if prior_categories:catalog["localizedCategories"]=prior_categories
    manifest=json.dumps(catalog,ensure_ascii=False,separators=(",",":"),sort_keys=True).encode()+b"\n"
    if len(manifest)>(96_000 if schema==1 else 512*1024): raise ValueError("manifest too large")
    out.mkdir(parents=True)
    for sha,data in objects.items(): (out/(sha+".jpg")).write_bytes(data)
    (out/"catalog.json").write_bytes(manifest)
    return dict(photos=len(photos),priorPhotos=prior_count,newPhotos=len(objects),imageBytes=sum(map(len,objects.values())),manifestBytes=len(manifest),manifestSHA256=hashlib.sha256(manifest).hexdigest(),schemaVersion=schema,priorManifestSHA256=prior_sha)
if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("source",type=pathlib.Path); p.add_argument("metadata",type=pathlib.Path);p.add_argument("out",type=pathlib.Path)
    p.add_argument("--revision",type=int,required=True)
    p.add_argument("--schema-version",type=int,choices=(1,2),default=1)
    p.add_argument("--prior-manifest",type=pathlib.Path)
    p.add_argument("--prior-sha256")
    p.add_argument("--localized-categories",type=pathlib.Path)
    a=p.parse_args()
    print(json.dumps(prepare(a.source.resolve(),a.metadata,a.out,a.revision,a.schema_version,a.prior_manifest,a.prior_sha256,a.localized_categories),sort_keys=True))
