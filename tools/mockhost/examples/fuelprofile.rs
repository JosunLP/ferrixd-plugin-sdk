//! Print the fuel of repeated 8 KiB messages (finds GC spikes).
fn main() {
    let path = std::env::args().nth(1).expect("plugin.wasm");
    let wasm = std::fs::read(path).unwrap();
    let mut p = ferrix_mockhost::Plugin::load("demo", &wasm, ferrix_mockhost::conformance::world())
        .unwrap();
    let big = "x".repeat(8 * 1024);
    let payload = serde_json::json!({"source":"alice","target":"#lobby","text":big}).to_string();
    let mut fuels: Vec<u64> = (0..500)
        .map(|_| p.call("ferrix_on_message_v2", &payload).fuel_used)
        .collect();
    let mem = p.memory_bytes();
    fuels.sort_unstable();
    println!(
        "min {} median {} p99 {} max {} memory {}",
        fuels[0], fuels[250], fuels[495], fuels[499], mem
    );
}
