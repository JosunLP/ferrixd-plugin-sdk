//! Call one hook repeatedly: `repeat <plugin.wasm> <hook> <payload> <count>`.
fn main() {
    let a: Vec<String> = std::env::args().collect();
    let wasm = std::fs::read(&a[1]).unwrap();
    let mut p = ferrix_mockhost::Plugin::load("demo", &wasm, ferrix_mockhost::conformance::world())
        .unwrap();
    for i in 0..a[4].parse::<usize>().unwrap() {
        let out = p.call(&a[2], &a[3]);
        println!(
            "{i}: trap={:?} logs={:?} fuel={}",
            out.trap,
            out.logs.iter().map(|l| &l.text).collect::<Vec<_>>(),
            out.fuel_used
        );
    }
}
