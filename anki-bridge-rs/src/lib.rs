//! C ABI bridge for the Anki Rust backend.
//!
//! Exposes functions matching the pattern used by AnkiDroid's JNI bridge,
//! adapted for C ABI (Swift interop via XCFramework).

use std::os::raw::c_int;
use std::slice;

use anki::backend::{init_backend, Backend};

mod aux;

/// Create a new Anki backend instance.
///
/// # Safety
/// - `init_data` must point to a valid buffer of `init_len` bytes containing
///   a serialized `BackendInit` protobuf message (or be null for defaults).
/// - `out_ptr` must point to writable memory for a single i64.
///
/// Returns 0 on success, -1 on error.
#[no_mangle]
pub unsafe extern "C" fn anki_open_backend(
    init_data: *const u8,
    init_len: usize,
    out_ptr: *mut i64,
) -> c_int {
    let init_bytes: &[u8] = if init_data.is_null() || init_len == 0 {
        // Empty init → default BackendInit (empty preferred_langs, server=false)
        b""
    } else {
        unsafe { slice::from_raw_parts(init_data, init_len) }
    };

    // If empty bytes, encode a default BackendInit
    let effective_bytes: Vec<u8>;
    let bytes_to_use = if init_bytes.is_empty() {
        use prost::Message;
        let default_init = anki_proto::backend::BackendInit::default();
        effective_bytes = default_init.encode_to_vec();
        &effective_bytes
    } else {
        init_bytes
    };

    match init_backend(bytes_to_use) {
        Ok(backend) => {
            let boxed = Box::new(backend);
            let ptr = Box::into_raw(boxed) as i64;
            unsafe { *out_ptr = ptr };
            0
        }
        Err(e) => {
            eprintln!("anki_open_backend failed: {e:?}");
            -1
        }
    }
}

/// Execute a backend RPC method via protobuf.
///
/// # Safety
/// - `backend_ptr` must be a valid pointer returned by `anki_open_backend`.
/// - `input_data`/`input_len` must describe a valid protobuf request.
/// - `out_data`/`out_len` receive the response (caller frees with `anki_free_response`).
///
/// Returns 0 on success (out_data has the response protobuf),
///         1 on backend error (out_data has the error protobuf),
///        -1 on FFI error.
#[no_mangle]
pub unsafe extern "C" fn anki_run_method(
    backend_ptr: i64,
    service: u32,
    method: u32,
    input_data: *const u8,
    input_len: usize,
    out_data: *mut *mut u8,
    out_len: *mut usize,
) -> c_int {
    let backend = unsafe { &*(backend_ptr as *const Backend) };

    let input = if input_data.is_null() || input_len == 0 {
        &[]
    } else {
        unsafe { slice::from_raw_parts(input_data, input_len) }
    };

    if service == aux::SERVICE {
        return match aux::dispatch(backend, method, input) {
            Ok(output) => {
                set_output(output, out_data, out_len);
                0
            }
            Err(err_bytes) => {
                set_output(err_bytes, out_data, out_len);
                1
            }
        };
    }

    match backend.run_service_method(service, method, input) {
        Ok(output) => {
            set_output(output, out_data, out_len);
            0 // success
        }
        Err(err_bytes) => {
            set_output(err_bytes, out_data, out_len);
            1 // backend error (response contains error protobuf)
        }
    }
}

/// Free a response buffer allocated by `anki_run_method`.
#[no_mangle]
pub unsafe extern "C" fn anki_free_response(data: *mut u8, len: usize) {
    if !data.is_null() && len > 0 {
        let _ = unsafe { Vec::from_raw_parts(data, len, len) };
    }
}

/// Close and destroy the backend instance.
#[no_mangle]
pub unsafe extern "C" fn anki_close_backend(backend_ptr: i64) {
    if backend_ptr != 0 {
        let _ = unsafe { Box::from_raw(backend_ptr as *mut Backend) };
    }
}

// -- Helpers --

unsafe fn set_output(data: Vec<u8>, out_data: *mut *mut u8, out_len: *mut usize) {
    let len = data.len();
    if len > 0 {
        let mut boxed = data.into_boxed_slice();
        let ptr = boxed.as_mut_ptr();
        std::mem::forget(boxed);
        unsafe {
            *out_data = ptr;
            *out_len = len;
        }
    } else {
        unsafe {
            *out_data = std::ptr::null_mut();
            *out_len = 0;
        }
    }
}

// MARK: - Host HTTP transport

/// Host callback that performs one HTTP POST.
///
/// `request_json` is UTF-8 JSON `{"url": String, "headers": [[name, value]]}`;
/// `body` is the raw request body. On return the host fills
/// `out_meta_json` with UTF-8 JSON
/// `{"status": u16, "headers": [[name, value]], "error": String?,
///   "offline": bool, "timed_out": bool}` and `out_body` with the response
/// body. Both buffers must come from `malloc`; this crate frees them.
pub type AnkiHttpCallback = unsafe extern "C" fn(
    request_json: *const u8,
    request_json_len: usize,
    body: *const u8,
    body_len: usize,
    out_meta_json: *mut *mut u8,
    out_meta_json_len: *mut usize,
    out_body: *mut *mut u8,
    out_body_len: *mut usize,
);

extern "C" {
    fn free(ptr: *mut std::ffi::c_void);
}

#[derive(serde::Serialize)]
struct HostRequestMeta<'a> {
    url: &'a str,
    headers: &'a [(String, String)],
}

#[derive(serde::Deserialize, Default)]
#[serde(default)]
struct HostResponseMeta {
    status: u16,
    headers: Vec<(String, String)>,
    error: Option<String>,
    offline: bool,
    timed_out: bool,
}

/// Takes ownership of a malloc'd buffer and copies it out.
unsafe fn take_buffer(ptr: *mut u8, len: usize) -> Vec<u8> {
    if ptr.is_null() {
        return Vec::new();
    }
    let out = unsafe { slice::from_raw_parts(ptr, len) }.to_vec();
    unsafe { free(ptr.cast()) };
    out
}

/// Routes every sync request through `callback` instead of the engine's own
/// socket-based HTTP client. Process-wide and set-once.
///
/// Returns 0 when installed, 1 if a transport was already set, -1 on a null
/// callback.
///
/// # Safety
/// `callback` must stay valid for the life of the process and be safe to
/// call from any thread.
#[no_mangle]
pub unsafe extern "C" fn anki_set_http_transport(callback: Option<AnkiHttpCallback>) -> c_int {
    use anki::sync::http_client::transport::{
        set_http_transport, TransportError, TransportResponse,
    };
    let Some(callback) = callback else { return -1 };
    let installed = set_http_transport(Box::new(move |request| {
        let failure = |message: String| TransportError {
            message,
            offline: false,
            timed_out: false,
        };
        let meta = serde_json::to_vec(&HostRequestMeta {
            url: &request.url,
            headers: &request.headers,
        })
        .map_err(|e| failure(e.to_string()))?;
        let mut meta_ptr: *mut u8 = std::ptr::null_mut();
        let mut meta_len: usize = 0;
        let mut body_ptr: *mut u8 = std::ptr::null_mut();
        let mut body_len: usize = 0;
        unsafe {
            callback(
                meta.as_ptr(),
                meta.len(),
                request.body.as_ptr(),
                request.body.len(),
                &mut meta_ptr,
                &mut meta_len,
                &mut body_ptr,
                &mut body_len,
            )
        };
        let meta = unsafe { take_buffer(meta_ptr, meta_len) };
        let body = unsafe { take_buffer(body_ptr, body_len) };
        let meta: HostResponseMeta = serde_json::from_slice(&meta)
            .map_err(|e| failure(format!("bad transport response: {e}")))?;
        if let Some(message) = meta.error {
            return Err(TransportError {
                message,
                offline: meta.offline,
                timed_out: meta.timed_out,
            });
        }
        Ok(TransportResponse {
            status: meta.status,
            headers: meta.headers,
            body,
        })
    }));
    if installed {
        0
    } else {
        1
    }
}
