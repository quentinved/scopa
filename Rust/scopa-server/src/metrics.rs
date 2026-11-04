//! A few counters in Prometheus' text format, served on loopback only: what is open now, and
//! what has gone wrong since the start.

use std::sync::atomic::{AtomicI64, AtomicU64, Ordering};

#[derive(Default)]
pub struct Metrics {
    requests: AtomicU64,
    server_errors: AtomicU64,
    identity_refusals: AtomicU64,
    sockets: AtomicI64,
    rooms: AtomicI64,
    queue: AtomicI64,
}

impl Metrics {
    pub fn request(&self, status: u16) {
        self.requests.fetch_add(1, Ordering::Relaxed);
        if status >= 500 {
            self.server_errors.fetch_add(1, Ordering::Relaxed);
        }
    }

    pub fn identity_refused(&self) {
        self.identity_refusals.fetch_add(1, Ordering::Relaxed);
    }

    pub fn socket_opened(&self) {
        self.sockets.fetch_add(1, Ordering::Relaxed);
    }

    pub fn socket_closed(&self) {
        self.sockets.fetch_sub(1, Ordering::Relaxed);
    }

    pub fn room_opened(&self) {
        self.rooms.fetch_add(1, Ordering::Relaxed);
    }

    pub fn room_closed(&self) {
        self.rooms.fetch_sub(1, Ordering::Relaxed);
    }

    pub fn set_queue(&self, seekers: usize) {
        self.queue.store(seekers as i64, Ordering::Relaxed);
    }

    pub fn sockets(&self) -> i64 {
        self.sockets.load(Ordering::Relaxed)
    }

    /// The exposition, with presence counted at the moment of asking.
    pub fn render(&self, presence: usize) -> String {
        let lines = [
            (
                "scopa_http_requests_total",
                "counter",
                "Requests answered.",
                self.requests.load(Ordering::Relaxed) as i64,
            ),
            (
                "scopa_http_server_errors_total",
                "counter",
                "Requests answered 5xx.",
                self.server_errors.load(Ordering::Relaxed) as i64,
            ),
            (
                "scopa_identity_refusals_total",
                "counter",
                "Game Center signatures refused.",
                self.identity_refusals.load(Ordering::Relaxed) as i64,
            ),
            ("scopa_sockets", "gauge", "Table sockets open.", self.sockets.load(Ordering::Relaxed)),
            ("scopa_rooms", "gauge", "Relay tables open.", self.rooms.load(Ordering::Relaxed)),
            (
                "scopa_queue_seekers",
                "gauge",
                "Searches in the ranked queue at the last poll.",
                self.queue.load(Ordering::Relaxed),
            ),
            ("scopa_presence_players", "gauge", "Players whose heartbeat is current.", presence as i64),
        ];
        let mut out = String::new();
        for (name, kind, help, value) in lines {
            out.push_str(&format!("# HELP {name} {help}\n# TYPE {name} {kind}\n{name} {value}\n"));
        }
        out
    }
}
