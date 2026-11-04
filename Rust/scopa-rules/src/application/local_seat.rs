use crate::domain::player::Player;

/// A chair at a table played on one phone: either somebody who takes the phone when their
/// turn comes round, or a bot that plays itself.
#[derive(Clone, Debug, PartialEq, Eq, Hash)]
pub enum LocalSeat {
    Person { name: String },
    Bot { name: String },
}

impl LocalSeat {
    pub fn name(&self) -> &str {
        match self {
            LocalSeat::Person { name } | LocalSeat::Bot { name } => name,
        }
    }

    pub fn is_bot(&self) -> bool {
        matches!(self, LocalSeat::Bot { .. })
    }

    /// The seated players and the bot seats among them, in seat order. Seat identifiers are
    /// positional because nothing here crosses a network: the phone is the whole table.
    pub fn table(seats: &[LocalSeat]) -> (Vec<Player>, Vec<usize>) {
        let players = seats
            .iter()
            .enumerate()
            .map(|(index, seat)| Player { is_bot: seat.is_bot(), ..Player::new(format!("seat-{index}"), seat.name()) })
            .collect();
        let bots = (0..seats.len()).filter(|index| seats[*index].is_bot()).collect();
        (players, bots)
    }
}
