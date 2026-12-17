//! Read only audited image ranges from the supported Steam build.
//! stdout = repeated little-endian width, height and BGRA8 pixel frames.
use oozextract::Extractor;
use sha2::{Digest, Sha256};
use std::fs::File;
use std::io::{self, Read, Seek, SeekFrom, Write};
use std::path::PathBuf;

const INDEX: &str = concat!(include_str!("../stock.txt"), "\n", include_str!("../cars.txt"));
type Result<T> = std::result::Result<T, Box<dyn std::error::Error>>;

fn frame(file: &mut File, key: &str, out: &mut impl Write) -> Result<()> {
    let row = INDEX.lines().find(|s| s.split_whitespace().next() == Some(key))
        .ok_or("Unknown preview")?;
    let fields: Vec<_> = row.split_whitespace().collect();
    let (w, h): (usize, usize) = (fields[2].parse()?, fields[3].parse()?);
    file.seek(SeekFrom::Start(fields[4].parse()?))?;
    let skip: usize = fields[5].parse()?;
    let mut digest = Sha256::new();
    let mut blocks = Vec::new();
    for item in &fields[7..] {
        let mut sizes = item.split(':');
        let n: usize = sizes.next().ok_or("size")?.parse()?;
        let raw: usize = sizes.next().ok_or("length")?.parse()?;
        let mut data = vec![0; n];
        file.read_exact(&mut data)?;
        file.seek(SeekFrom::Current(((16 - n % 16) % 16) as i64))?;
        digest.update(&data);
        blocks.push((data, raw, sizes.next()));
    }
    if format!("{:x}", digest.finalize()) != fields[6] {
        return Err("Preview data differs from supported build".into());
    }
    let mut decoder = Extractor::new();
    let mut decoded = Vec::new();
    for (block, raw, method) in blocks {
        let pos = decoded.len();
        match method {
            Some("0") if block.len() == raw => decoded.extend_from_slice(&block),
            Some("1") => {
                decoded.resize(pos + raw, 0);
                if decoder.read_from_slice(&block, &mut decoded[pos..])? != raw {
                    return Err("Incomplete texture block".into());
                }
            }
            _ => return Err("Unsupported compression".into()),
        }
    }
    let src = decoded.get(skip..).ok_or("Missing mip")?;
    let mut pixels = vec![0u32; w * h];
    let mut bytes = Vec::with_capacity(w * h * 4);
    match fields[1] {
        "PF_BC7" => texture2ddecoder::decode_bc7(src, w, h, &mut pixels)?,
        "PF_DXT5" => texture2ddecoder::decode_bc3(src, w, h, &mut pixels)?,
        "PF_B8G8R8A8" => bytes.extend_from_slice(src.get(..w*h*4).ok_or("Short frame")?),
        _ => return Err("Unsupported pixel format".into()),
    }
    if bytes.is_empty() {
        for pixel in pixels { bytes.extend_from_slice(&pixel.to_le_bytes()); }
    }
    out.write_all(&(w as u32).to_le_bytes())?;
    out.write_all(&(h as u32).to_le_bytes())?;
    out.write_all(&bytes)?;
    Ok(())
}

fn main() -> Result<()> {
    let mut args = std::env::args_os().skip(1);
    let game = PathBuf::from(args.next().ok_or("Game folder required")?);
    let id = args.next().ok_or("Variant required")?.into_string().map_err(|_| "Invalid ID")?;
    let mut file = File::open(game.join("acr/Content/Paks/pakchunk1-Windows.ucas"))?;
    let mut out = io::stdout().lock();
    if args.next().as_deref() == Some(std::ffi::OsStr::new("car")) {
        return frame(&mut file, &format!("{id}.car"), &mut out);
    }
    frame(&mut file, &format!("{id}.photo"), &mut out)?;
    frame(&mut file, &format!("{id}.route"), &mut out)
}
