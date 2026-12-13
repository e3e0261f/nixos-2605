use std::fs;
use std::io::{Read, Write};
use std::net::{IpAddr, SocketAddr, TcpStream};
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::{Duration, Instant};

const COUNT: usize = 30;
const INTERVAL_MS: u64 = 300;
const TIMEOUT_MS: u64 = 1500;
const OUT_FILE: &str = "/etc/nixos/modules/opennic-tester/best_opennic.txt";

// 完整收錄清單中全部 94 個 OpenNIC IP 端點 (含 IPv4 與 IPv6)
const SERVERS: &[(&str, &str)] = &[
    ("ns4.any.dns.opennic.glue", "134.195.4.2"),
    ("ns1.at.dns.opennic.glue", "37.252.191.197"),
    ("ns1.at.dns.opennic.glue", "2a00:63c1:10:197::2"),
    ("ns2.at.dns.opennic.glue", "46.102.156.180"),
    ("ns2.at.dns.opennic.glue", "2a0d:f302:114:2069::1"),
    ("ns2.au.dns.opennic.glue", "103.1.184.110"),
    (
        "ns2.au.dns.opennic.glue",
        "2404:9400:3:0:216:3eff:fee8:fb36",
    ),
    ("ns3.au.dns.opennic.glue", "112.213.35.91"),
    ("ns5.au.dns.opennic.glue", "168.138.12.137"),
    (
        "ns5.au.dns.opennic.glue",
        "2603:c023:c002:f4aa:9e63:198d:9c4:cced",
    ),
    ("ns1.br.dns.opennic.glue", "163.176.209.196"),
    ("ns1.br.dns.opennic.glue", "2603:c021:c011:f00::ffff"),
    ("ns1.ca.dns.opennic.glue", "148.113.235.58"),
    ("ns1.ca.dns.opennic.glue", "2607:5300:205:300::28a5"),
    ("ns1.vd.ch.dns.opennic.glue", "31.3.128.55"),
    ("ns1.vd.ch.dns.opennic.glue", "2a0d:d05:401:e900::5"),
    ("ns1.de.dns.opennic.glue", "185.189.58.124"),
    ("ns2.de.dns.opennic.glue", "80.152.203.134"),
    ("ns2.de.dns.opennic.glue", "2003:a:64b:3b00::4"),
    ("ns3.de.dns.opennic.glue", "193.31.24.55"),
    ("ns3.de.dns.opennic.glue", "2a03:4000:2b:1217::1"),
    ("ns4.de.dns.opennic.glue", "80.153.146.105"),
    ("ns4.de.dns.opennic.glue", "2003:a:812:5700::6"),
    ("ns5.de.dns.opennic.glue", "2a01:239:37b:9d00::2"),
    ("ns6.de.dns.opennic.glue", "45.142.178.124"),
    ("ns6.de.dns.opennic.glue", "2a03:4000:4a:12a::dead:beef"),
    ("ns8.de.dns.opennic.glue", "37.230.128.111"),
    ("ns8.de.dns.opennic.glue", "2a0c:d480:c1c1:1286::17"),
    ("ns22.de.dns.opennic.glue", "185.189.58.124"),
    ("ns25.de.dns.opennic.glue", "88.198.92.222"),
    ("ns25.de.dns.opennic.glue", "2a01:4f8:1c0c:82c0::1"),
    ("ns27.de.dns.opennic.glue", "217.91.179.72"),
    ("ns27.de.dns.opennic.glue", "2003:a:133:1500::8"),
    ("ns28.de.dns.opennic.glue", "152.53.15.127"),
    (
        "ns28.de.dns.opennic.glue",
        "2a03:4000:006b:0191:9825:1cff:fe34:0bbe",
    ),
    ("ns29.de.dns.opennic.glue", "194.36.144.87"),
    (
        "ns29.de.dns.opennic.glue",
        "2a03:4000:4d:c92:88c0:96ff:fec6:b9d",
    ),
    ("ns30.de.dns.opennic.glue", "130.61.64.122"),
    ("ns31.de.dns.opennic.glue", "195.10.195.195"),
    ("ns31.de.dns.opennic.glue", "2a00:f826:8:2::195"),
    ("ns34.de.dns.opennic.glue", "130.61.69.123"),
    ("ns1.by.de.dns.opennic.glue", "88.198.92.222"),
    ("ns1.by.de.dns.opennic.glue", "2a01:4f8:1c0c:82c0::1"),
    ("ns8.he.de.dns.opennic.glue", "94.247.43.254"),
    ("ns8.he.de.dns.opennic.glue", "2a00:f826:8:1::254"),
    ("ns1.fi.dns.opennic.glue", "65.21.1.106"),
    ("ns1.fi.dns.opennic.glue", "2a01:4f9:c011:83d::1"),
    ("ns5.fi.dns.opennic.glue", "95.216.99.249"),
    ("ns5.fi.dns.opennic.glue", "2a01:4f9:2b:1305::2"),
    ("ns8.fr.dns.opennic.glue", "91.190.185.43"),
    ("ns8.fr.dns.opennic.glue", "2001:470:1f15:b80::53"),
    ("ns4.eng.gb.dns.opennic.glue", "185.132.43.64"),
    ("ns4.eng.gb.dns.opennic.glue", "2a00:da00:f477:9e00::1"),
    ("ns6.eng.gb.dns.opennic.glue", "172.237.108.174"),
    (
        "ns6.eng.gb.dns.opennic.glue",
        "2600:3c13::2000:31ff:fe1f:32b2",
    ),
    ("ns1.esy.gr.dns.opennic.glue", "192.71.166.92"),
    ("ns1.esy.gr.dns.opennic.glue", "2a03:f80:30:192:71:166:92:1"),
    ("ns2.in.dns.opennic.glue", "161.118.188.37"),
    (
        "ns2.in.dns.opennic.glue",
        "2603:c021:4005:563c:0:aa31:4a80:a695",
    ),
    ("ns1.jp.dns.opennic.glue", "104.64.128.211"),
    ("ns1.jp.dns.opennic.glue", "2400:8905::2000:e0ff:fe1a:3034"),
    ("ns2.jp.dns.opennic.glue", "172.233.66.93"),
    ("ns2.jp.dns.opennic.glue", "2400:8905::f03c:95ff:fe0b:9ffe"),
    ("ns1.ke.dns.opennic.glue", "102.212.230.8"),
    ("ns1.no.dns.opennic.glue", "185.181.61.24"),
    ("ns1.no.dns.opennic.glue", "2a03:94e0:1804::1"),
    ("ns4.pl.dns.opennic.glue", "185.226.181.19"),
    ("ns4.pl.dns.opennic.glue", "2001:470:71:6dc::53"),
    ("ns1.sg.dns.opennic.glue", "172.104.178.107"),
    ("ns1.sg.dns.opennic.glue", "2400:8901::2000:36ff:fe2f:ca15"),
    ("ns1.ea.sg.dns.opennic.glue", "103.25.202.192"),
    ("ns1.ist.tr.dns.opennic.glue", "185.65.206.121"),
    ("ns1.co.us.dns.opennic.glue", "63.231.92.27"),
    ("ns1.fl.us.dns.opennic.glue", "142.196.173.2"),
    ("ns1.fl.us.dns.opennic.glue", "2603:9001:f01:ad99::1000"),
    (
        "ns9.ga.us.dns.opennic.glue",
        "2600:3c02::f03c:91ff:fe84:cb54",
    ),
    ("ns2.il.us.dns.opennic.glue", "172.234.31.73"),
    (
        "ns2.il.us.dns.opennic.glue",
        "2600:3c06::2000:8dff:fece:254f",
    ),
    ("ns3.in.us.dns.opennic.glue", "2001:470:1f10:c6::20"),
    ("ns2.mo.us.dns.opennic.glue", "147.93.130.20"),
    ("ns2.mo.us.dns.opennic.glue", "2605:a140:3015:4386::1"),
    ("ns3.mo.us.dns.opennic.glue", "204.12.237.197"),
    ("ns3.mo.us.dns.opennic.glue", "2602:f992:e0:c0::2"),
    ("ns4.mo.us.dns.opennic.glue", "173.208.212.205"),
    ("ns4.mo.us.dns.opennic.glue", "2602:f992:ec:1::2"),
    ("ns3.nj.us.dns.opennic.glue", "74.208.111.223"),
    ("ns4.nj.us.dns.opennic.glue", "185.116.236.101"),
    ("ns2.or.us.dns.opennic.glue", "147.135.40.4"),
    ("ns1.tx.us.dns.opennic.glue", "45.56.66.11"),
    (
        "ns1.tx.us.dns.opennic.glue",
        "2600:3c00::2000:bcff:fefe:14c0",
    ),
    ("ns1.va.us.dns.opennic.glue", "204.152.218.124"),
    ("ns3.va.us.dns.opennic.glue", "15.204.135.28"),
    ("ns3.va.us.dns.opennic.glue", "2604:2dc0:100:4c8::d"),
    ("ns1.wa.us.dns.opennic.glue", "144.202.80.220"),
    (
        "ns1.wa.us.dns.opennic.glue",
        "2001:19f0:8000:4f87:5400:06ff:fe43:8f58",
    ),
];

#[derive(Clone)]
struct StatResult {
    host: String,
    ip: String,
    min: f64,
    avg: f64,
    max: f64,
    jitter: f64,
    loss: f64,
}

// 構造標準 DNS TCP 查詢封包 (查詢 opennic.glue A 記錄)
fn build_dns_tcp_query() -> Vec<u8> {
    let payload: [u8; 30] = [
        0x12, 0x34, 0x01, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, b'o', b'p',
        b'e', b'n', b'n', b'i', b'c', 0x04, b'g', b'l', b'u', b'e', 0x00, 0x00, 0x01, 0x00, 0x01,
    ];
    let mut packet = Vec::with_capacity(32);
    packet.extend_from_slice(&(payload.len() as u16).to_be_bytes());
    packet.extend_from_slice(&payload);
    packet
}

fn query_once(addr: SocketAddr, query: &[u8]) -> Option<f64> {
    let start = Instant::now();
    let mut stream = TcpStream::connect_timeout(&addr, Duration::from_millis(TIMEOUT_MS)).ok()?;
    stream
        .set_read_timeout(Some(Duration::from_millis(TIMEOUT_MS)))
        .ok()?;
    stream
        .set_write_timeout(Some(Duration::from_millis(TIMEOUT_MS)))
        .ok()?;
    stream.write_all(query).ok()?;

    let mut len_buf = [0u8; 2];
    stream.read_exact(&mut len_buf).ok()?;
    let resp_len = u16::from_be_bytes(len_buf) as usize;
    if resp_len < 12 {
        return None;
    }
    let mut resp_buf = vec![0u8; resp_len];
    stream.read_exact(&mut resp_buf).ok()?;

    Some(start.elapsed().as_secs_f64() * 1000.0)
}

fn test_node(host: &str, ip_str: &str, query: &[u8]) -> Option<StatResult> {
    let ip: IpAddr = ip_str.parse().ok()?;
    let addr = SocketAddr::new(ip, 53);

    // 先發送 1 次探測包，離線節點 1.5 秒內並發淘汰
    query_once(addr, query)?;

    let mut times = Vec::with_capacity(COUNT);
    for i in 0..COUNT {
        if let Some(ms) = query_once(addr, query) {
            times.push(ms);
        }
        if i + 1 < COUNT {
            thread::sleep(Duration::from_millis(INTERVAL_MS));
        }
    }

    if times.is_empty() {
        return None;
    }

    let n = times.len() as f64;
    let loss = ((COUNT - times.len()) as f64 / COUNT as f64) * 100.0;
    let min = times.iter().cloned().fold(f64::INFINITY, f64::min);
    let max = times.iter().cloned().fold(f64::NEG_INFINITY, f64::max);
    let avg = times.iter().sum::<f64>() / n;
    let jitter = if times.len() > 1 {
        let var = times.iter().map(|&t| (t - avg).powi(2)).sum::<f64>() / (n - 1.0);
        var.max(0.0).sqrt()
    } else {
        0.0
    };

    Some(StatResult {
        host: host.to_string(),
        ip: ip_str.to_string(),
        min,
        avg,
        max,
        jitter,
        loss,
    })
}

fn main() {
    println!(
        "🚀 啟動 Rust 全量並發 DNS 壓測 (共 {} 端點，每端點 {} 次)...",
        SERVERS.len(),
        COUNT
    );
    let query = Arc::new(build_dns_tcp_query());
    let results = Arc::new(Mutex::new(Vec::new()));
    let mut handles = Vec::new();

    for &(host, ip) in SERVERS {
        let q = Arc::clone(&query);
        let res = Arc::clone(&results);
        handles.push(thread::spawn(move || {
            if let Some(stat) = test_node(host, ip, &q) {
                println!(
                    "✔ {:<30} | {:<38} | Min:{:5.1} | Avg:{:6.1} | Max:{:6.1} | Jitter:{:5.1}ms | Loss:{:.1}%",
                    stat.host, stat.ip, stat.min, stat.avg, stat.max, stat.jitter, stat.loss
                );
                res.lock().unwrap().push(stat);
            }
        }));
    }

    for h in handles {
        let _ = h.join();
    }

    let mut valid: Vec<StatResult> = results
        .lock()
        .unwrap()
        .iter()
        .filter(|r| r.loss == 0.0)
        .cloned()
        .collect();
    if valid.is_empty() {
        println!("❌ 無 0% 掉包節點，保留現有設定。");
        return;
    }

    valid.sort_by(|a, b| a.avg.partial_cmp(&b.avg).unwrap());
    println!("\n🏆 【延遲最低 Top 5】");
    for r in valid.iter().take(5) {
        println!(
            "  {:<30} | {:<38} | 平均: {:6.2} ms (Min:{:.1} / Max:{:.1} / 抖動:{:.2} ms)",
            r.host, r.ip, r.avg, r.min, r.max, r.jitter
        );
    }

    if let Some(best_v4) = valid.iter().find(|r| !r.ip.contains(':')) {
        let _ = fs::write(OUT_FILE, format!("{}\n", best_v4.ip));
        println!(
            "\n💾 已將最佳 IPv4 ({} - {}) 寫入 {}",
            best_v4.host, best_v4.ip, OUT_FILE
        );
    }

    valid.sort_by(|a, b| a.jitter.partial_cmp(&b.jitter).unwrap());
    println!("\n🛡️ 【最穩定 Top 5 (最小抖動)】");
    for r in valid.iter().take(5) {
        println!(
            "  {:<30} | {:<38} | 抖動: {:6.2} ms (平均:{:.2} / Min:{:.1} / Max:{:.1} ms)",
            r.host, r.ip, r.jitter, r.avg, r.min, r.max
        );
    }
}
