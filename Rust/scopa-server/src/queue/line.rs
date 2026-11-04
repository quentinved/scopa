//! The ranked queue itself, with no I/O: whoever is searching for a ranked game, paired the
//! moment a second player arrives. A port of `rankedline.ts`, decision for decision.
//!
//! Every search is one line, so two people searching at the same time always meet, whatever
//! their league, format or build. A duo searches as one: the phone that invited seeks with its
//! teammate named, and the teammate's phone follows that search. Pairs only meet pairs.
//!
//! Seekers are kept in the order they joined, as the Worker's `Map` kept them, because that
//! order breaks ties.

use scopa_wire::queue::{FollowAnswer, Format, Pairing, SeekAnswer};

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Teammate {
    pub player: String,
    pub name: String,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum State {
    Waiting,
    Pending,
    Paired,
}

#[derive(Clone, Debug)]
struct Seeker {
    /// Which object this is, as the Worker compared seekers by identity.
    serial: u64,
    player: String,
    /// One id per search on the phone, so a new search starts fresh.
    search: String,
    name: String,
    format: Format,
    teammate: Option<Teammate>,
    /// The teammate's phone has followed this search. A pair is only paired once it has, so a
    /// teammate on an older app, which never follows, is never stranded at a room.
    followed: bool,
    since: i64,
    seen: i64,
    state: State,
    partner: Option<String>,
    pairing: Option<Pairing>,
    paired_at: Option<i64>,
    delivered: bool,
}

/// Two seekers reserved for each other while their room opens.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Match {
    host: (String, u64),
    guest: (String, u64),
    /// Who deals, and in which format: the room is opened for them.
    pub host_player: String,
    pub host_name: String,
    pub format: Format,
}

impl Match {
    pub fn host(&self) -> &str {
        &self.host.0
    }

    pub fn guest(&self) -> &str {
        &self.guest.0
    }
}

pub struct Line {
    seekers: Vec<Seeker>,
    next_serial: u64,
    /// A phone that stops asking is gone after this.
    stale_ms: i64,
    /// A pairing is kept this long so a late poll still learns where to sit.
    paired_ms: i64,
}

/// A pair only meets a pair whose teammate is following, a solo only a solo, and nobody meets
/// their own teammate.
fn meets(a: &Seeker, b: &Seeker) -> bool {
    if (a.format == Format::Duo) != (b.format == Format::Duo) {
        return false;
    }
    if a.format == Format::Duo && !(a.followed && b.followed) {
        return false;
    }
    let players =
        |seeker: &Seeker| [Some(seeker.player.clone()), seeker.teammate.as_ref().map(|mate| mate.player.clone())];
    let theirs = players(b);
    !players(a).iter().flatten().any(|player| theirs.iter().flatten().any(|other| other == player))
}

/// The names a duo's leader reads out for the other side.
fn side_of(seeker: &Seeker) -> Option<Vec<String>> {
    seeker.teammate.as_ref().map(|mate| vec![seeker.name.clone(), mate.name.clone()])
}

impl Line {
    pub fn new(stale_ms: i64, paired_ms: i64) -> Line {
        Line { seekers: Vec::new(), next_serial: 1, stale_ms, paired_ms }
    }

    fn get(&self, player: &str) -> Option<&Seeker> {
        self.seekers.iter().find(|seeker| seeker.player == player)
    }

    fn get_mut(&mut self, player: &str) -> Option<&mut Seeker> {
        self.seekers.iter_mut().find(|seeker| seeker.player == player)
    }

    /// The seeker under `player`, if it is still the one with this serial.
    fn same(&mut self, (player, serial): &(String, u64)) -> Option<&mut Seeker> {
        self.get_mut(player).filter(|seeker| seeker.serial == *serial)
    }

    /// Records a poll, and answers with the pairing once its room is open.
    pub fn seek(
        &mut self,
        player: &str,
        name: &str,
        format: Format,
        now: i64,
        search: &str,
        teammate: Option<Teammate>,
    ) -> SeekAnswer {
        self.prune(now);
        if self.get(player).map(|seeker| seeker.search.as_str()) != Some(search) {
            self.leave(player);
        }
        match self.get_mut(player) {
            Some(known) => {
                known.seen = now;
                if known.state == State::Waiting {
                    known.format = format;
                    known.name = name.to_string();
                    if known.teammate.as_ref().map(|mate| &mate.player) != teammate.as_ref().map(|mate| &mate.player) {
                        known.followed = false;
                    }
                    known.teammate = teammate;
                }
            }
            None => {
                let serial = self.next_serial;
                self.next_serial += 1;
                self.seekers.push(Seeker {
                    serial,
                    player: player.into(),
                    search: search.into(),
                    name: name.into(),
                    format,
                    teammate,
                    followed: false,
                    since: now,
                    seen: now,
                    state: State::Waiting,
                    partner: None,
                    pairing: None,
                    paired_at: None,
                    delivered: false,
                });
            }
        }
        let searching = self.waiting_besides(player);
        let me = self.get_mut(player).expect("just recorded");
        if me.state == State::Paired {
            me.delivered = true;
        }
        SeekAnswer { searching, pairing: if me.state == State::Paired { me.pairing.clone() } else { None } }
    }

    /// The teammate's poll: the leader's search, and its pairing once the leader has heard of
    /// it, so a leader who takes the house instead is never followed to a room.
    pub fn follow(&mut self, player: &str, leader: &str, now: i64) -> FollowAnswer {
        self.prune(now);
        let Some(lead) =
            self.get_mut(leader).filter(|lead| lead.teammate.as_ref().is_some_and(|mate| mate.player == player))
        else {
            return FollowAnswer { searching: 0, in_line: false, pairing: None };
        };
        lead.followed = true;
        let told = lead.state == State::Paired && lead.delivered;
        let pairing = if told { lead.pairing.clone() } else { None };
        FollowAnswer { searching: self.waiting_besides(leader), in_line: true, pairing }
    }

    /// Reserves a partner for a waiting player: same format first, then anyone, oldest first.
    pub fn find_match(&mut self, player: &str) -> Option<Match> {
        let me = self.get(player).filter(|me| me.state == State::Waiting)?.clone();
        let mut others: Vec<&Seeker> = self
            .seekers
            .iter()
            .filter(|other| other.player != player && other.state == State::Waiting && meets(&me, other))
            .collect();
        others.sort_by_key(|other| (other.format != me.format, other.since));
        let partner = (*others.first()?).clone();
        let (host, guest) = if partner.since <= me.since { (partner, me) } else { (me, partner) };
        for (seeker, other) in [(&host, &guest), (&guest, &host)] {
            let reserved = self.get_mut(&seeker.player).expect("in the line");
            reserved.state = State::Pending;
            reserved.partner = Some(other.player.clone());
        }
        Some(Match {
            host: (host.player.clone(), host.serial),
            guest: (guest.player.clone(), guest.serial),
            host_player: host.player.clone(),
            host_name: host.name.clone(),
            format: host.format,
        })
    }

    fn reserved(&mut self, seeker: &(String, u64), other: &str) -> bool {
        self.same(seeker)
            .is_some_and(|seeker| seeker.state == State::Pending && seeker.partner.as_deref() == Some(other))
    }

    /// The room is open: both players are told where to sit on their next poll. False when one
    /// of them left while it was opening, which puts the other back in the line.
    pub fn settle(&mut self, found: &Match, code: &str, now: i64) -> bool {
        let host_held = self.reserved(&found.host, &found.guest.0);
        let guest_held = self.reserved(&found.guest, &found.host.0);
        if !host_held || !guest_held {
            for (held, seeker) in [(host_held, &found.host), (guest_held, &found.guest)] {
                if held && let Some(seeker) = self.same(seeker) {
                    release(seeker);
                }
            }
            return false;
        }
        let host = self.get(&found.host.0).expect("reserved").clone();
        let guest = self.get(&found.guest.0).expect("reserved").clone();
        let pairing = |opponent: &Seeker| Pairing {
            code: code.into(),
            host: host.player.clone(),
            format: host.format,
            opponent: opponent.name.clone(),
            opponents: side_of(opponent),
        };
        let (for_host, for_guest) = (pairing(&guest), pairing(&host));
        for (seeker, pairing) in [(&found.host, for_host), (&found.guest, for_guest)] {
            let seeker = self.same(seeker).expect("reserved");
            seeker.pairing = Some(pairing);
            seeker.state = State::Paired;
            seeker.paired_at = Some(now);
            seeker.delivered = false;
        }
        true
    }

    /// The room could not be opened: both go back to waiting.
    pub fn unmatch(&mut self, found: &Match) {
        for seeker in [&found.host, &found.guest] {
            if let Some(seeker) = self.same(seeker) {
                release(seeker);
            }
        }
    }

    /// A player who stopped searching. A partner who has not heard of the pairing waits on.
    pub fn leave(&mut self, player: &str) {
        let Some(at) = self.seekers.iter().position(|seeker| seeker.player == player) else { return };
        let me = self.seekers.remove(at);
        if let Some(partner) = me.partner.and_then(|partner| self.get_mut(&partner))
            && !partner.delivered
        {
            release(partner);
        }
    }

    pub fn size(&self) -> usize {
        self.seekers.len()
    }

    /// Others waiting who could be paired with this player: pairs for a pair, solos for a solo.
    fn waiting_besides(&self, player: &str) -> u32 {
        let me = self.get(player);
        let fits = |seeker: &&Seeker| {
            seeker.player != player && seeker.state == State::Waiting && me.is_none_or(|me| meets(me, seeker))
        };
        self.seekers.iter().filter(fits).count() as u32
    }

    /// Drops searches that stopped polling and pairings nobody came back for, in the order
    /// they joined, each judged as the ones before it left things.
    fn prune(&mut self, now: i64) {
        let order: Vec<(String, u64)> =
            self.seekers.iter().map(|seeker| (seeker.player.clone(), seeker.serial)).collect();
        for seeker in order {
            let (stale_ms, paired_ms) = (self.stale_ms, self.paired_ms);
            let expired = self.same(&seeker).is_some_and(|seeker| match seeker.state {
                State::Paired => now - seeker.paired_at.unwrap_or(now) > paired_ms,
                _ => now - seeker.seen > stale_ms,
            });
            if expired {
                self.leave(&seeker.0);
            }
        }
    }
}

fn release(seeker: &mut Seeker) {
    seeker.state = State::Waiting;
    seeker.partner = None;
    seeker.pairing = None;
    seeker.paired_at = None;
    seeker.delivered = false;
}
