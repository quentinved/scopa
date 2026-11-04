//! One open table as an actor: a task that owns the room's sockets and its timers, and takes
//! one command at a time from its inbox. That is what a Durable Object was, in process.
//!
//! The relay never looks inside an envelope: frames are routed by their `to` and passed on as
//! they came, so the rules of Scopa stay with whoever deals.

use std::collections::{HashMap, VecDeque};
use std::sync::Arc;
use std::time::Duration;

use scopa_wire::room::{Address, Down, Outbound, Seat};
use tokio::sync::{mpsc, oneshot};
use tokio::time::{Instant, MissedTickBehavior};

use crate::body::js_length;
use crate::config;

/// Averaged over this long, as the Worker did.
const RATE_WINDOW: Duration = Duration::from_secs(5);

/// The room as it was opened. It never changes.
#[derive(Clone, Debug)]
pub struct RoomRecord {
    pub code: String,
    /// The player id of whoever opened it. They deal.
    pub host: String,
    pub host_name: String,
    pub capacity: u32,
    /// Milliseconds since 1970.
    pub opened_at: i64,
}

/// What a connection's writer is handed.
#[derive(Debug)]
pub enum Out {
    Text(String),
    Close(u16, &'static str),
}

/// Why a socket was turned away, before it was upgraded.
#[derive(Debug, PartialEq, Eq)]
pub enum Refused {
    Full,
    Gone,
}

pub enum Command {
    Status(oneshot::Sender<Vec<Seat>>),
    Join { seat: Seat, out: mpsc::UnboundedSender<Out>, reply: oneshot::Sender<Result<u64, Refused>> },
    Frame { conn: u64, text: String },
    Gone { conn: u64 },
}

struct Conn {
    id: u64,
    seat: Seat,
    out: mpsc::UnboundedSender<Out>,
}

pub struct Room {
    record: Arc<RoomRecord>,
    limits: config::Rooms,
    conns: Vec<Conn>,
    next_conn: u64,
    /// When the last person left; `None` while somebody is in.
    empty_since: Option<Instant>,
    /// When the room stops, whatever is happening in it.
    ends_at: Instant,
    recent: HashMap<String, VecDeque<Instant>>,
}

impl Room {
    /// A room with nobody in it yet, so one opened and never sat at is swept with the rest.
    pub fn new(record: Arc<RoomRecord>, limits: config::Rooms, ends_at: Instant) -> Room {
        Room {
            record,
            limits,
            conns: Vec::new(),
            next_conn: 1,
            empty_since: Some(Instant::now()),
            ends_at,
            recent: HashMap::new(),
        }
    }

    /// Takes commands until the room is swept, then closes every socket. `on_end` runs last.
    pub async fn run(mut self, mut inbox: mpsc::UnboundedReceiver<Command>, on_end: impl FnOnce(&RoomRecord)) {
        let mut sweep = tokio::time::interval(Duration::from_secs(self.limits.sweep_minutes.max(1) * 60));
        sweep.set_missed_tick_behavior(MissedTickBehavior::Delay);
        sweep.tick().await;
        loop {
            tokio::select! {
                command = inbox.recv() => match command {
                    Some(command) => self.handle(command),
                    None => break,
                },
                _ = sweep.tick() => if self.is_over() { break },
            }
        }
        for conn in &self.conns {
            let _ = conn.out.send(Out::Close(1000, "table closed"));
        }
        on_end(&self.record);
    }

    /// Up all day, or empty past the grace.
    fn is_over(&self) -> bool {
        let grace = Duration::from_secs(self.limits.empty_grace_minutes * 60);
        Instant::now() >= self.ends_at || self.empty_since.is_some_and(|since| since.elapsed() > grace)
    }

    fn handle(&mut self, command: Command) {
        match command {
            Command::Status(reply) => {
                let _ = reply.send(self.seats());
            }
            Command::Join { seat, out, reply } => {
                let _ = reply.send(self.join(seat, out));
            }
            Command::Frame { conn, text } => self.relay(conn, &text),
            Command::Gone { conn } => self.departed(conn),
        }
    }

    /// A player who is already here is reconnecting: their old socket is the stale one, and its
    /// closing is not a departure.
    fn join(&mut self, seat: Seat, out: mpsc::UnboundedSender<Out>) -> Result<u64, Refused> {
        if Instant::now() >= self.ends_at {
            return Err(Refused::Gone);
        }
        for stale in self.conns.iter().filter(|conn| conn.seat.id == seat.id) {
            let _ = stale.out.send(Out::Close(1000, "replaced"));
        }
        self.conns.retain(|conn| conn.seat.id != seat.id);
        let present = self.seats();
        if present.len() + 1 > self.record.capacity as usize {
            return Err(Refused::Full);
        }
        let id = self.next_conn;
        self.next_conn += 1;
        let welcome = Down::Welcome {
            you: seat.id.clone(),
            host: self.record.host.clone(),
            capacity: self.record.capacity,
            present,
        };
        let _ = out.send(Out::Text(frame(&welcome)));
        self.tell(&Down::Joined { player: seat.id.clone(), name: seat.name.clone() }, &seat.id);
        self.conns.push(Conn { id, seat, out });
        self.empty_since = None;
        Ok(id)
    }

    fn relay(&mut self, conn: u64, text: &str) {
        let Some(sender) = self.conns.iter().find(|known| known.id == conn).map(|known| known.seat.id.clone()) else {
            return;
        };
        if js_length(text) > self.limits.max_message_bytes || !self.allow(&sender) {
            return;
        }
        let Ok(outbound) = serde_json::from_str::<Outbound>(text) else { return };
        let relay = frame(&Down::Relay { from: sender.clone(), data: outbound.data });
        let target = match Address::parse(&outbound.to) {
            Address::All => {
                self.send_where(|seat| seat.id != sender, &relay);
                return;
            }
            Address::Host => self.record.host.clone(),
            Address::Player(id) => id,
        };
        if target != sender {
            self.send_where(|seat| seat.id == target, &relay);
        }
    }

    /// A socket closed. A reconnect closes the old socket just after the new one arrived,
    /// which is not a departure.
    fn departed(&mut self, conn: u64) {
        let Some(at) = self.conns.iter().position(|known| known.id == conn) else { return };
        let seat = self.conns.remove(at).seat;
        if self.conns.iter().any(|other| other.seat.id == seat.id) {
            return;
        }
        self.tell(&Down::Left { player: seat.id.clone() }, &seat.id);
        self.recent.remove(&seat.id);
        if self.conns.is_empty() {
            self.empty_since = Some(Instant::now());
        }
    }

    /// Everyone in the room, once each, in the order they first sat.
    fn seats(&self) -> Vec<Seat> {
        let mut seats: Vec<Seat> = Vec::new();
        for conn in &self.conns {
            match seats.iter_mut().find(|seat| seat.id == conn.seat.id) {
                Some(seat) => seat.name = conn.seat.name.clone(),
                None => seats.push(conn.seat.clone()),
            }
        }
        seats
    }

    /// A control frame to everybody but `except`.
    fn tell(&self, down: &Down, except: &str) {
        self.send_where(|seat| seat.id != except, &frame(down));
    }

    fn send_where(&self, wanted: impl Fn(&Seat) -> bool, text: &str) {
        for conn in self.conns.iter().filter(|conn| wanted(&conn.seat)) {
            let _ = conn.out.send(Out::Text(text.to_string()));
        }
    }

    /// Per player, averaged over RATE_WINDOW. A turn of Scopa is a handful of messages.
    fn allow(&mut self, player: &str) -> bool {
        let now = Instant::now();
        let budget = self.limits.messages_per_second as usize * RATE_WINDOW.as_secs() as usize;
        let stamps = self.recent.entry(player.to_string()).or_default();
        while stamps.front().is_some_and(|at| now.duration_since(*at) >= RATE_WINDOW) {
            stamps.pop_front();
        }
        if stamps.len() >= budget {
            return false;
        }
        stamps.push_back(now);
        true
    }
}

fn frame(down: &Down) -> String {
    serde_json::to_string(down).unwrap_or_default()
}
