//! Small C interface for Liva (dart:ffi): Persian speech file -> text.
use std::ffi::{CStr, CString, c_char};
use tinyasr::{Models, Transcription};

fn run(asr: &str, vad: &str, pcm: &str) -> Result<String, String> {
    let raw = std::fs::read(pcm).map_err(|e| e.to_string())?;
    // 16 kHz mono PCM16 little-endian, as recorded on the Kotlin side.
    let audio: Vec<f32> = raw.chunks_exact(2).map(|b| i16::from_le_bytes([b[0], b[1]]) as f32 / 32768.0).collect();
    let mut models = Models::load_file(asr, vad)?;
    let cores = std::thread::available_parallelism().map_or(1, |n| n.get());
    models.set_threads(cores.min(2));
    let mut job = Transcription::new(&models, "fa", 4)?;
    job.push(&audio);
    job.finish();
    let mut out = String::new();
    while let Some(words) = job.next() {
        for w in words {
            if !out.is_empty() && !w.join {
                out.push(' ');
            }
            out.push_str(&w.text);
        }
    }
    Ok(out)
}

/// Buffer for the Dart side to write a NUL-terminated path into. Free with `liva_free`.
#[unsafe(no_mangle)]
pub extern "C" fn liva_alloc(len: usize) -> *mut u8 {
    Box::into_raw(vec![0u8; len].into_boxed_slice()) as *mut u8
}

/// # Safety
/// `p` must come from `liva_alloc(len)`.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn liva_free(p: *mut u8, len: usize) {
    unsafe { drop(Box::from_raw(std::ptr::slice_from_raw_parts_mut(p, len))) }
}

/// Returns "+text" on success, "-reason" on failure. Free with `liva_free_text`.
///
/// # Safety
/// The arguments must be NUL-terminated UTF-8.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn liva_transcribe(asr: *const c_char, vad: *const c_char, pcm: *const c_char) -> *mut c_char {
    let s = |p: *const c_char| unsafe { CStr::from_ptr(p) }.to_string_lossy().into_owned();
    let out = match run(&s(asr), &s(vad), &s(pcm)) {
        Ok(t) => format!("+{t}"),
        Err(e) => format!("-{e}"),
    };
    CString::new(out).unwrap_or_default().into_raw()
}

/// # Safety
/// `p` must come from `liva_transcribe`.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn liva_free_text(p: *mut c_char) {
    unsafe { drop(CString::from_raw(p)) }
}
