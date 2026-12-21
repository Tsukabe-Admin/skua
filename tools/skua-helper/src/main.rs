//! skua-helper: the background jobs Skua (a Quickshell bar) cannot do in QML.
//!
//! ```text
//! skua-helper bluetooth     answer BlueZ's pairing questions (bluetooth.rs)
//! skua-helper night-light   warm the screens' colours (night_light.rs, gamma.rs)
//! skua-helper clipboard     keep a clipboard history (clipboard/mod.rs)
//! skua-helper network       say what the network pill shows when it changes (network.rs)
//! skua-helper wallpaper     sample the original wallpaper while the colour editor is open
//! skua-helper render        stage the theme and file templates on Apply
//! skua-helper --version
//! ```
//!
//! The bar starts each job as its own process, so one job failing never stops
//! another, and talks to it one line of JSON at a time (protocol.rs).

mod bluetooth;
mod clipboard;
mod gamma;
mod network;
mod night_light;
mod protocol;
mod render;
mod wallpaper;

use std::process::ExitCode;

const USAGE: &str = "usage: skua-helper <job>

jobs:
  bluetooth    answer BlueZ's pairing questions for Skua
  night-light  warm the screens' colours to a temperature Skua sends
  clipboard    keep Skua's clipboard history and answer pastes from it
  network      tell Skua the default route, its address and the Wi-Fi name
               whenever they change
  wallpaper    suggest and pick colours from the original wallpaper
  render       stage wallpaper colours and app templates before installation

  --version    print the version
";

fn main() -> ExitCode {
    match std::env::args().nth(1).as_deref() {
        Some("bluetooth") => bluetooth::run(),
        Some("night-light") => night_light::run(),
        Some("clipboard") => clipboard::run(),
        Some("network") => network::run(),
        Some("wallpaper") => wallpaper::run(),
        Some("render") => render::run(),
        Some("--version" | "-V") => {
            println!("skua-helper {}", protocol::VERSION);
            ExitCode::SUCCESS
        }
        _ => {
            eprint!("{USAGE}");
            ExitCode::from(2)
        }
    }
}
