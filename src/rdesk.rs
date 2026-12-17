use hbb_common::{config, whoami};
use serde_json::{json, Map, Value};

pub const RDESK_APP_NAME: &str = "RDesk";

pub fn init_rdesk_defaults() {
    if let Ok(mut app_name) = config::APP_NAME.write() {
        if app_name.as_str() == "RustDesk" || app_name.is_empty() {
            *app_name = RDESK_APP_NAME.to_owned();
        }
    }

    if let Ok(mut local_defaults) = config::DEFAULT_LOCAL_SETTINGS.write() {
        local_defaults
            .entry("lang".to_owned())
            .or_insert_with(|| "es".to_owned());
        local_defaults
            .entry("enable-check-update".to_owned())
            .or_insert_with(|| "N".to_owned());
    }

    // Seguridad por defecto orientada a soporte a clientes:
    // - Confirmación manual obligatoria en pantalla (approve-mode = click)
    // - Si se habilita contraseña, usar clave temporal rotativa de 8 caracteres
    // - Desactivar autoupdate contra servidores oficiales de RustDesk
    if let Ok(mut server_defaults) = config::DEFAULT_SETTINGS.write() {
        server_defaults
            .entry("approve-mode".to_owned())
            .or_insert_with(|| "click".to_owned());
        server_defaults
            .entry("verification-method".to_owned())
            .or_insert_with(|| "use-temporary-password".to_owned());
        server_defaults
            .entry("temporary-password-length".to_owned())
            .or_insert_with(|| "8".to_owned());
        server_defaults
            .entry("allow-auto-update".to_owned())
            .or_insert_with(|| "N".to_owned());
    }

    if let Some(server) = option_env!("RDESK_RENDEZVOUS_SERVER") {
        let server = server.trim();
        if !server.is_empty() {
            if let Ok(mut prod) = config::PROD_RENDEZVOUS_SERVER.write() {
                if prod.is_empty() {
                    *prod = server.to_owned();
                }
            }
        }
    }

    if let Some(pub_key) = option_env!("RDESK_PUB_KEY") {
        let pub_key = pub_key.trim();
        if !pub_key.is_empty() {
            if let Ok(mut hard) = config::HARD_SETTINGS.write() {
                hard.entry("key".to_owned())
                    .or_insert_with(|| pub_key.to_owned());
            }
        }
    }
}

pub fn collect_system_diagnostics() -> Value {
    let mut info = Map::new();
    info.insert("brand".into(), json!("RDesk by MiApp.cl"));
    info.insert("os".into(), json!(whoami::platform().to_string()));
    info.insert("arch".into(), json!(std::env::consts::ARCH));
    info.insert("cpu_cores".into(), json!(num_cpus::get()));
    info.insert("collected_at".into(), json!(chrono::Utc::now().to_rfc3339()));

    if let Some(detail) = get_os_detail() {
        info.insert("os_detail".into(), json!(detail));
    }
    if let Some((total_mb, avail_mb)) = get_memory_mb() {
        info.insert("mem_total_mb".into(), json!(total_mb));
        info.insert("mem_avail_mb".into(), json!(avail_mb));
    }
    if let Some((total_gb, free_gb, mount)) = get_primary_disk_gb() {
        info.insert("disk_mount".into(), json!(mount));
        info.insert("disk_total_gb".into(), json!(total_gb));
        info.insert("disk_free_gb".into(), json!(free_gb));
    }
    if let Some(uptime_secs) = get_uptime_secs() {
        info.insert("uptime_secs".into(), json!(uptime_secs));
    }
    let ips = get_local_ipv4s();
    if !ips.is_empty() {
        info.insert("local_ips".into(), json!(ips));
    }

    Value::Object(info)
}

fn get_local_ipv4s() -> Vec<String> {
    let mut ips = Vec::new();
    #[cfg(not(target_os = "ios"))]
    {
        for iface in default_net::get_interfaces() {
            for ipv4 in iface.ipv4 {
                if !ipv4.addr.is_loopback() && !ipv4.addr.is_link_local() {
                    let s = ipv4.addr.to_string();
                    if !ips.contains(&s) {
                        ips.push(s);
                    }
                }
            }
        }
    }
    ips
}

#[cfg(target_os = "windows")]
fn get_os_detail() -> Option<String> {
    use winreg::{enums::HKEY_LOCAL_MACHINE, RegKey};
    let hklm = RegKey::predef(HKEY_LOCAL_MACHINE);
    let key = hklm
        .open_subkey("SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion")
        .ok()?;
    let product: String = key.get_value("ProductName").ok()?;
    let display: String = key.get_value("DisplayVersion").unwrap_or_default();
    let build: String = key.get_value("CurrentBuild").unwrap_or_default();
    let mut parts = vec![product];
    if !display.is_empty() {
        parts.push(display);
    }
    if !build.is_empty() {
        parts.push(format!("Build {}", build));
    }
    Some(parts.join(" "))
}

#[cfg(target_os = "linux")]
fn get_os_detail() -> Option<String> {
    let content = std::fs::read_to_string("/etc/os-release").ok()?;
    for line in content.lines() {
        if let Some(val) = line.strip_prefix("PRETTY_NAME=") {
            return Some(val.trim_matches('"').to_owned());
        }
    }
    None
}

#[cfg(target_os = "macos")]
fn get_os_detail() -> Option<String> {
    let out = std::process::Command::new("sw_vers")
        .arg("-productVersion")
        .output()
        .ok()?;
    if out.status.success() {
        let ver = String::from_utf8_lossy(&out.stdout).trim().to_owned();
        if !ver.is_empty() {
            return Some(format!("macOS {}", ver));
        }
    }
    None
}

#[cfg(not(any(target_os = "windows", target_os = "linux", target_os = "macos")))]
fn get_os_detail() -> Option<String> {
    None
}

#[cfg(target_os = "windows")]
fn get_memory_mb() -> Option<(u64, u64)> {
    use windows::Win32::System::SystemInformation::{GlobalMemoryStatusEx, MEMORYSTATUSEX};
    let mut mem = MEMORYSTATUSEX {
        dwLength: std::mem::size_of::<MEMORYSTATUSEX>() as u32,
        ..Default::default()
    };
    unsafe { GlobalMemoryStatusEx(&mut mem) }.ok()?;
    Some((
        mem.ullTotalPhys / (1024 * 1024),
        mem.ullAvailPhys / (1024 * 1024),
    ))
}

#[cfg(target_os = "linux")]
fn get_memory_mb() -> Option<(u64, u64)> {
    let content = std::fs::read_to_string("/proc/meminfo").ok()?;
    let mut total_kb: Option<u64> = None;
    let mut avail_kb: Option<u64> = None;
    for line in content.lines() {
        if let Some(rest) = line.strip_prefix("MemTotal:") {
            total_kb = rest.split_whitespace().next().and_then(|v| v.parse().ok());
        } else if let Some(rest) = line.strip_prefix("MemAvailable:") {
            avail_kb = rest.split_whitespace().next().and_then(|v| v.parse().ok());
        }
    }
    Some((total_kb? / 1024, avail_kb.unwrap_or(0) / 1024))
}

#[cfg(target_os = "macos")]
fn get_memory_mb() -> Option<(u64, u64)> {
    let out = std::process::Command::new("sysctl")
        .args(["-n", "hw.memsize"])
        .output()
        .ok()?;
    if !out.status.success() {
        return None;
    }
    let bytes: u64 = String::from_utf8_lossy(&out.stdout).trim().parse().ok()?;
    Some((bytes / (1024 * 1024), 0))
}

#[cfg(not(any(target_os = "windows", target_os = "linux", target_os = "macos")))]
fn get_memory_mb() -> Option<(u64, u64)> {
    None
}

#[cfg(target_os = "windows")]
fn get_primary_disk_gb() -> Option<(u64, u64, String)> {
    use windows::{
        core::PCWSTR,
        Win32::Storage::FileSystem::GetDiskFreeSpaceExW,
    };
    let drive = std::env::var("SystemDrive").unwrap_or_else(|_| "C:".to_owned());
    let root = format!("{}\\", drive.trim_end_matches('\\'));
    let wide: Vec<u16> = root.encode_utf16().chain(std::iter::once(0)).collect();
    let mut free_avail: u64 = 0;
    let mut total: u64 = 0;
    let mut total_free: u64 = 0;
    unsafe {
        GetDiskFreeSpaceExW(
            PCWSTR::from_raw(wide.as_ptr()),
            Some(&mut free_avail),
            Some(&mut total),
            Some(&mut total_free),
        )
    }
    .ok()?;
    let gb = 1024 * 1024 * 1024;
    Some((total / gb, free_avail / gb, drive))
}

#[cfg(any(target_os = "linux", target_os = "macos"))]
fn get_primary_disk_gb() -> Option<(u64, u64, String)> {
    let out = std::process::Command::new("df")
        .args(["-k", "/"])
        .output()
        .ok()?;
    if !out.status.success() {
        return None;
    }
    let text = String::from_utf8_lossy(&out.stdout);
    let line = text.lines().nth(1)?;
    let cols: Vec<&str> = line.split_whitespace().collect();
    if cols.len() < 4 {
        return None;
    }
    let total_kb: u64 = cols[1].parse().ok()?;
    let avail_kb: u64 = cols[3].parse().ok()?;
    Some((total_kb / (1024 * 1024), avail_kb / (1024 * 1024), "/".to_owned()))
}

#[cfg(not(any(target_os = "windows", target_os = "linux", target_os = "macos")))]
fn get_primary_disk_gb() -> Option<(u64, u64, String)> {
    None
}

#[cfg(target_os = "windows")]
fn get_uptime_secs() -> Option<u64> {
    use windows::Win32::System::SystemInformation::GetTickCount64;
    Some(unsafe { GetTickCount64() } / 1000)
}

#[cfg(target_os = "linux")]
fn get_uptime_secs() -> Option<u64> {
    let content = std::fs::read_to_string("/proc/uptime").ok()?;
    let secs: f64 = content.split_whitespace().next()?.parse().ok()?;
    Some(secs as u64)
}

#[cfg(not(any(target_os = "windows", target_os = "linux")))]
fn get_uptime_secs() -> Option<u64> {
    None
}
