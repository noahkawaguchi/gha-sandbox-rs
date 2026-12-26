#[cfg(all(test, target_os = "macos"))]
compile_error!("oh no, testing on macOS!");

pub mod env;
pub mod math;
