use std::collections::BTreeMap;
use std::io::Write;
use zellij_tile::prelude::*;

const LOG_PATH: &str = "/cache/duplicate-detect.log";

#[derive(Default)]
struct DuplicateDetector {
    plugin_id: u32,
    client_id: u16,
    permissions_granted: bool,
    load_count: usize,
}

fn log(msg: &str) {
    let _ = std::fs::OpenOptions::new()
        .create(true)
        .append(true)
        .open(LOG_PATH)
        .and_then(|mut f| writeln!(f, "{msg}"));
}

fn count_marker_files() -> usize {
    std::fs::read_dir("/cache/")
        .map(|entries| {
            entries
                .flatten()
                .filter(|e| {
                    e.file_name()
                        .to_str()
                        .is_some_and(|n| n.starts_with("instance-") && n.ends_with(".marker"))
                })
                .count()
        })
        .unwrap_or(0)
}

impl ZellijPlugin for DuplicateDetector {
    fn load(&mut self, _config: BTreeMap<String, String>) {
        // Write a unique marker file. Each WASM instance has its own
        // linear memory, so statics are not shared. The /cache/ directory
        // is shared across all instances of the same plugin, so counting
        // files is the reliable way to detect duplicates.
        let marker = format!(
            "/cache/instance-{}.marker",
            std::time::SystemTime::now()
                .duration_since(std::time::UNIX_EPOCH)
                .unwrap_or_default()
                .as_nanos()
        );
        let _ = std::fs::write(&marker, "");

        log(&format!("LOAD marker={marker}"));

        subscribe(&[
            EventType::PermissionRequestResult,
            EventType::Timer,
        ]);
        request_permission(&[PermissionType::ReadApplicationState]);
        set_timeout(1.0);
        set_selectable(false);
    }

    fn update(&mut self, event: Event) -> bool {
        match event {
            Event::PermissionRequestResult(PermissionStatus::Granted) => {
                self.permissions_granted = true;
                let ids = get_plugin_ids();
                self.plugin_id = ids.plugin_id;
                self.client_id = ids.client_id;
                self.load_count = count_marker_files();

                log(&format!(
                    "PERMISSION GRANTED plugin_id={} client_id={} load_count={}",
                    self.plugin_id, self.client_id, self.load_count
                ));
            }
            Event::Timer(_) => {
                self.load_count = count_marker_files();
                set_timeout(1.0);
            }
            _ => {}
        }
        false
    }

    fn render(&mut self, _rows: usize, _cols: usize) {}
}

register_plugin!(DuplicateDetector);
