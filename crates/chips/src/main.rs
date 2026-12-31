//! The default build of chips. The list below is all that is in it.

mod check;
mod evidence;
mod files;
mod hash;
mod hash_list;
mod read;
mod receipt;
mod verify;
mod verify_receipt;
mod words;

use chips_plugin::Plugin;
use std::process::ExitCode;

fn main() -> ExitCode {
    let plugins: [&dyn Plugin; 8] = [
        &hash::Hash,
        &hash_list::HashList,
        &verify::Verify,
        &read::Read,
        &evidence::Evidence,
        &receipt::Receipt,
        &verify_receipt::VerifyReceipt,
        &check::Check,
    ];
    chips_plugin::main(env!("CARGO_PKG_VERSION"), &plugins)
}
